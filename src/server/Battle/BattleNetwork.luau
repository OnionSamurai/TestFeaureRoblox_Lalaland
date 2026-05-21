--[[
	Battle test remotes, per-player BattleSession, Heartbeat replication.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local HttpService = game:GetService("HttpService")

local ServerRoot = script.Parent.Parent
local ProfileServiceBootstrap = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService"))
local SummonRosterSync = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Summon"):WaitForChild("SummonRosterSync"))
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local BattleSession = require(script.Parent:WaitForChild("BattleSession"))
local ParticipantState = require(script.Parent:WaitForChild("PlayerBattleParticipantState"))
local CardCatalog = require(script.Parent:WaitForChild("Cards"):WaitForChild("CardCatalog"))
local BattleProfile = require(script.Parent:WaitForChild("BattleProfile"))
local MonsterRewardGrant = require(script.Parent:WaitForChild("Monsters"):WaitForChild("MonsterRewardGrant"))
local ZoneEncounterDirector = require(script.Parent:WaitForChild("ZoneEncounterDirector"))
local ProximityBattleBridge = require(script.Parent:WaitForChild("ProximityBattleBridge"))
local ReinforcementSelector = require(script.Parent:WaitForChild("Monsters"):WaitForChild("ReinforcementSelector"))
local MonsterSlotLayout = require(script.Parent:WaitForChild("Monsters"):WaitForChild("MonsterSlotLayout"))
local BattleTargetResolver = require(script.Parent:WaitForChild("Targeting"):WaitForChild("TargetResolver"))
local SummonWorldVisuals = require(script.Parent:WaitForChild("SummonWorldVisuals"))
local SummonEquipService = require(script.Parent:WaitForChild("Summon"):WaitForChild("SummonEquipService"))
local SummonSwitchCooldown = require(script.Parent:WaitForChild("SummonSwitchCooldown"))
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))
local LogPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("LogPolicy"))

local PUSH_INTERVAL = 0.12
local PLAY_COOLDOWN = 0.15
local VFX_REMOTE_NAME = "BattlePlayVfx"
local SUMMON_SWITCH_VFX_SET_ID = "TaggedVfxOrchestrator"
local SUMMON_SWITCH_VFX_SOURCE_PATH = "Assets/VFXs/VFXset/Core/SummonSwitch"
--- Throttle repeated BattleEnterTest (world Engage); party joins pass `joinSessionId` and skip this.
local ENGAGE_REQUEST_COOLDOWN = 2.5
local WORLD_HP_CURRENT_ATTR = "BattleHpCurrent"
local WORLD_HP_MAX_ATTR = "BattleHpMax"
local MAX_REINFORCEMENT_DEFAULT = 6
local REINFORCEMENT_EVAL_PERIOD = 0.35
--- Surviving world monsters after **player defeat**: idle ~this long (re-engage allowed), then cartoony sink despawn.
local DEFEAT_ESCAPE_DELAY_SEC = 10
--- Engage: ease anchored hosts into front fan before first snapshot / proximity winner payload.
local ENGAGE_SLOT_LAYOUT_TWEEN_SEC = 0.5
local ENGAGE_SLOT_LAYOUT_STYLE = Enum.EasingStyle.Back
local ENGAGE_SLOT_LAYOUT_DIR = Enum.EasingDirection.Out
local Log = DebugLog.scope("BattleNetwork")
local EMIT_SENSITIVE_DEBUG_EVENTS = LogPolicy.shouldEmitSensitiveLogs()

type EnemyKillRewardPayload = {
	contributorUserId: number?,
	monsterId: string,
	battleTargetId: string,
	goldMul: number,
	expMul: number,
}

local catalog = CardCatalog
local sessions: { [Player]: any } = {}
local sessionsById: { [string]: any } = {}
local sessionByPlayer: { [Player]: string } = {}
local sessionZoneIdBySession: { [string]: string } = {}
local participantsBySession: { [string]: { [Player]: boolean } } = {}
local sincePush: { [Player]: number } = {}
local reinforcementEvalAtBySession: { [string]: number } = {}
local lastPlayAt: { [Player]: number } = {}
local lastEngageRequestAt: { [Player]: number } = {}
--- Proximity auto-start defers `BattleradiusProximityWinnerBattle` until engage slot tweens finish + first snapshot.
local pendingProximityWinnerBattleBySessionId: { [string]: { player: Player, encounterMonsterId: string? } } = {}
local _keepJanitor: any = nil
local persistSessionEnemyHp: (session: any) -> ()
local clearWorldTargetsSession: (session: any) -> ()
local destroySessionTargetsInWorld: (session: any) -> ()
local buildSnapshotForParticipant: (sessionId: string, player: Player, session: any) -> any

local function getRemote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(name) :: RemoteEvent
end

local function emitBattleDebugEvent(player: Player, eventName: string, payload: { [string]: any })
	if not EMIT_SENSITIVE_DEBUG_EVENTS then
		return
	end
	local ev = ReplicatedStorage:FindFirstChild("BattleDebugEvent")
	if not ev or not ev:IsA("RemoteEvent") then
		return
	end
	ev:FireClient(player, eventName, payload)
end

--- Summon-switch and other world-anchored battle VFX must replicate to witnesses (co-op), not only the acting client.
local function fireBattleSkillVfxToAllClients(payload: { [string]: any })
	local remote = ReplicatedStorage:FindFirstChild(VFX_REMOTE_NAME)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireAllClients(payload)
	end
end

local function findPlayerCompanionOrb(player: Player): BasePart?
	local folder = Workspace:FindFirstChild("SummonWorldVisuals")
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local ownerId = player.UserId
	local fallbackByOwner: BasePart? = nil
	for _, ch in folder:GetChildren() do
		if not ch:IsA("BasePart") then
			continue
		end
		local p = ch :: BasePart
		local uid = p:GetAttribute("SummonOwnerUserId")
		if typeof(uid) ~= "number" or uid ~= ownerId then
			continue
		end
		if CollectionService:HasTag(p, "summon") then
			return p
		end
		if fallbackByOwner == nil then
			fallbackByOwner = p
		end
	end
	return fallbackByOwner
end

--- `outgoingWasDead`: active summon hit 0 HP and session auto-promoted (`recoverActiveSummonIfDeadAfterDamage`) — client uses for sink/fade Death VFX.
--- `deferSwitchBurstAfterFarewell`: false for roster wipe / manual switch; true only when promoting to another **alive** summon (client defers orb burst + aligns hand draw).
local function markCompanionSwitchTransition(player: Player, outgoingWasDead: boolean?, deferSwitchBurstAfterFarewell: boolean?)
	local orb = findPlayerCompanionOrb(player)
	if not orb then
		return
	end
	orb:SetAttribute("SummonSwitchTransitionToken", Workspace:GetServerTimeNow())
	orb:SetAttribute("SummonOutgoingDeadSwitch", outgoingWasDead == true)
	orb:SetAttribute("SummonDeferSwitchBurstAfterFarewell", deferSwitchBurstAfterFarewell == true)
end

local function battleSessionEligibleForDeferredSwitchBurst(session: any?): boolean
	if not session then
		return false
	end
	local ai = session.activeSummonEntityId
	if typeof(ai) ~= "string" or ai == "" then
		return false
	end
	local row = session.summonById[ai]
	return row ~= nil and type(row.hpCurrent) == "number" and row.hpCurrent > 0
end

--- Outside battle: set profile `activeSummonId` (no energy — battle session owns energy).
local function tryOverworldSummonSwitch(player: Player, summonDefId: string): boolean
	local logger = Log:withContext({
		playerName = player.Name,
		playerId = player.UserId,
		summonDefId = summonDefId,
	})
	if typeof(summonDefId) ~= "string" or summonDefId == "" then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: bad summon id type", {
			rawType = typeof(summonDefId),
		})
		return false
	end
	if not SummonDefs.get(summonDefId) then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: unknown summon definition")
		return false
	end
	local sheet = BattleProfile.resolveBattleSheet(player, nil)
	local loadout = sheet.summonLoadoutIds
	if type(loadout) ~= "table" then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: no loadout on sheet")
		return false
	end
	local allowed = false
	for _, id in loadout do
		if id == summonDefId then
			allowed = true
			break
		end
	end
	if not allowed then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: summon not in loadout")
		return false
	end
	if sheet.activeSummonId == summonDefId then
		logger:debug("summonSwitchNoop", "Overworld switch no-op because summon already active")
		return false
	end
	if not SummonSwitchCooldown.canSwitchNow(player) then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: global cooldown active")
		return false
	end
	local profile = ProfileServiceBootstrap.Profiles[player]
	if not profile then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: profile missing")
		return false
	end
	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		battle = {}
		profile.Data.Battle = battle
	end
	if not ParticipantState.summonDefCombatAlive(battle, summonDefId) then
		logger:warn("summonSwitchRejected", "Overworld switch rejected: summon has no combat HP")
		return false
	end
	battle.activeSummonId = summonDefId
	SummonSwitchCooldown.noteSuccessfulSwitch(player)
	logger:info("summonSwitchApplied", "Overworld summon switched successfully")
	return true
end

local function resolveOverworldNextSummonDefId(player: Player): string?
	local orderedLoadout: { string } = {}
	local seen: { [string]: boolean } = {}
	local function pushIfValid(raw: any)
		if type(raw) ~= "string" or raw == "" or seen[raw] then
			return
		end
		if not SummonDefs.get(raw) then
			return
		end
		seen[raw] = true
		table.insert(orderedLoadout, raw)
	end

	local profile = ProfileServiceBootstrap.Profiles[player]
	local active: string? = nil
	local battleForVitality: any = nil
	if profile and type(profile.Data.Battle) == "table" then
		local battle = profile.Data.Battle
		battleForVitality = battle
		active = if type(battle.activeSummonId) == "string" then battle.activeSummonId else nil
		if type(battle.summonLoadoutIds) == "table" then
			for _, id in battle.summonLoadoutIds do
				pushIfValid(id)
				if #orderedLoadout >= 3 then
					break
				end
			end
		end
	end

	if #orderedLoadout == 0 then
		return nil
	end

	local aliveOrdered: { string } = {}
	if type(battleForVitality) == "table" then
		for _, id in orderedLoadout do
			if ParticipantState.summonDefCombatAlive(battleForVitality, id) then
				table.insert(aliveOrdered, id)
			end
		end
	end

	if #aliveOrdered == 0 then
		return nil
	end

	local activeIdx = 0
	if type(active) == "string" and active ~= "" then
		for i, id in aliveOrdered do
			if id == active then
				activeIdx = i
				break
			end
		end
	end
	local nextIdx = if activeIdx > 0 then ((activeIdx % #aliveOrdered) + 1) else 1
	return aliveOrdered[nextIdx]
end

local function battleActiveSummonIsDown(session: any): boolean
	local aid = session.activeSummonEntityId
	if type(aid) ~= "string" or aid == "" then
		return true
	end
	local byId = session.summonById
	if type(byId) ~= "table" then
		return true
	end
	local row = (byId :: { [string]: any })[aid]
	if type(row) ~= "table" then
		return true
	end
	local hp = row.hpCurrent
	return type(hp) ~= "number" or hp <= 0
end

--- In battle, `BattleSwitchSummon` may send a **summon entity id** (`sum_...`) or the same **def id** (`summon_*`) used overworld.
local function resolveInBattleSwitchEntityId(session: any, rawId: string): string?
	local byTable = session.summonById
	if type(byTable) == "table" then
		local direct = (byTable :: { [string]: any })[rawId]
		if type(direct) == "table" then
			local hp = direct.hpCurrent
			if type(hp) == "number" and hp > 0 then
				local activeId = session.activeSummonEntityId
				if type(activeId) == "string" and activeId ~= "" and direct.summonEntityId == activeId then
					return nil
				end
				return rawId
			end
		end
	end
	local summons = session.summons
	if type(summons) ~= "table" then
		return nil
	end
	local activeId = session.activeSummonEntityId
	for _, row in summons :: { any } do
		if type(row) == "table" and row.summonDefId == rawId and type(row.summonEntityId) == "string" then
			local hp = row.hpCurrent
			if type(hp) == "number" and hp > 0 and row.summonEntityId ~= activeId then
				return row.summonEntityId
			end
		end
	end
	return nil
end

--- Deterministic slot mapping (1..3) using session roster order.
local function resolveInBattleSwitchEntityIdBySlot(session: any, slot: number): string?
	local roster = session.rosterSummonDefIds
	if type(roster) ~= "table" or slot < 1 or slot > #roster then
		return nil
	end
	local targetDefId = roster[slot]
	if type(targetDefId) ~= "string" or targetDefId == "" then
		return nil
	end
	local activeId = session.activeSummonEntityId
	local summons = session.summons
	if type(summons) ~= "table" then
		return nil
	end
	for _, row in summons :: { any } do
		if type(row) == "table" and row.summonDefId == targetDefId and type(row.summonEntityId) == "string" then
			local hp = row.hpCurrent
			if type(hp) == "number" and hp > 0 and row.summonEntityId ~= activeId then
				return row.summonEntityId
			end
		end
	end
	return nil
end

local function endSession(sessionId: string, reason: string)
	local session = sessionsById[sessionId]
	if not session then
		return
	end
	pendingProximityWinnerBattleBySessionId[sessionId] = nil
	session._engageLayoutHoldUntilServerTime = nil
	if reason == "victory" or reason == "escape" or reason == "defeat_escape" or reason == "defeat_disconnect" then
		destroySessionTargetsInWorld(session)
	else
		persistSessionEnemyHp(session)
	end
	do
		local profile = ProfileServiceBootstrap.Profiles[session.player]
		if profile then
			local battle = profile.Data.Battle
			if type(battle) ~= "table" then
				battle = {}
				profile.Data.Battle = battle
			end
			local hpMax = math.max(1, session.playerHpMax)
			local hpCurrent = math.clamp(session.playerHpCurrent, 0, hpMax)
			battle.playerBattleHpMax = hpMax
			battle.playerBattleHpCurrent = hpCurrent
			ParticipantState.persistSummonBeltAfterSessionEnds(battle, session)
			ParticipantState.applyPlayerBattleHpToHumanoid(session.player, hpCurrent, hpMax)
		end
	end
	local profileAfterPersist = ProfileServiceBootstrap.Profiles[session.player]
	if profileAfterPersist then
		SummonRosterSync.push(session.player, profileAfterPersist)
	end
	clearWorldTargetsSession(session)
	local participants = participantsBySession[sessionId]
	if participants then
		for p, _ in pairs(participants) do
			sessionByPlayer[p] = nil
			sessions[p] = nil
			sincePush[p] = nil
			getRemote("BattleSessionEnded"):FireClient(p, reason, sessionId)
		end
	end
	--- Session lookup cleared; companion orb should read profile `activeSummonId` (just persisted above).
	SummonWorldVisuals.syncCompanionVisualNow(session.player)
	if session.battleSessionId then
		participantsBySession[session.battleSessionId] = nil
		reinforcementEvalAtBySession[session.battleSessionId] = nil
		sessionZoneIdBySession[session.battleSessionId] = nil
	end
	sessionsById[sessionId] = nil
	session:destroy()
end

local function removeParticipantFromSession(sessionId: string, player: Player)
	local participants = participantsBySession[sessionId]
	if not participants then
		return
	end
	participants[player] = nil
	sessionByPlayer[player] = nil
	sessions[player] = nil
	sincePush[player] = nil
	if next(participants) == nil then
		participantsBySession[sessionId] = nil
	end
end

local function handleDisconnect(player: Player)
	local sid = sessionByPlayer[player]
	if not sid then
		return
	end
	local session = sessionsById[sid]
	if not session then
		sessionByPlayer[player] = nil
		sessions[player] = nil
		sincePush[player] = nil
		return
	end
	if session.player == player then
		session.playerHpCurrent = 0
		session.playerDefeated = true
		endSession(sid, "defeat_disconnect")
		return
	end
	removeParticipantFromSession(sid, player)
end

local function destroySession(player: Player)
	local sid = sessionByPlayer[player]
	if sid and sessionsById[sid] then
		endSession(sid, "exit")
		return
	end
	sessionByPlayer[player] = nil
	sessions[player] = nil
	sincePush[player] = nil
end

local function addParticipant(sessionId: string, player: Player, session: any)
	participantsBySession[sessionId] = participantsBySession[sessionId] or {}
	participantsBySession[sessionId][player] = true
	sessions[player] = session
	sessionByPlayer[player] = sessionId
	sincePush[player] = PUSH_INTERVAL
end

local function readAttrChain(first: Instance?, name: string): string?
	local cur: Instance? = first
	while cur do
		local v = cur:GetAttribute(name)
		if typeof(v) == "string" and v ~= "" then
			return v
		end
		cur = cur.Parent
	end
	return nil
end

local function readNumberAttrChain(first: Instance?, name: string): number?
	local cur: Instance? = first
	while cur do
		local v = cur:GetAttribute(name)
		if typeof(v) == "number" then
			return v
		end
		cur = cur.Parent
	end
	return nil
end

local function toEnemySnapshotFromWorld(session: any, battleTargetId: string, monsterId: string, host: BasePart): any
	local monsterDef = CatalogIndex.MonsterDefs.get(monsterId)
	if not monsterDef then
		return nil
	end
	local hpMaxAttr = host:GetAttribute(WORLD_HP_MAX_ATTR)
	local hpCurAttr = host:GetAttribute(WORLD_HP_CURRENT_ATTR)
	local hpMax = if typeof(hpMaxAttr) == "number" and hpMaxAttr > 0 then math.floor(hpMaxAttr + 0.5) else monsterDef.baseHp
	local hpCurrent = if typeof(hpCurAttr) == "number" then math.clamp(math.floor(hpCurAttr + 0.5), 0, hpMax) else hpMax
	local now = Workspace:GetServerTimeNow()
	return {
		battleTargetId = battleTargetId,
		displayName = monsterDef.label,
		monsterId = monsterId,
		hpCurrent = hpCurrent,
		hpMax = hpMax,
		shieldCurrent = 0,
		shieldMax = 0,
		actionCooldownSec = math.max(0.5, monsterDef.actionCooldownSec),
		nextActionServerTime = now + math.max(0.5, monsterDef.actionCooldownSec),
	}
end

local function resolveHostFromTagged(inst: Instance): Instance?
	if inst:IsA("Model") then
		return inst
	end
	local model = inst:FindFirstAncestorOfClass("Model")
	if model then
		return model
	end
	if inst:IsA("BasePart") then
		return inst
	end
	return nil
end

local function collectWorldHostsByTargetId(): { [string]: Instance }
	local out: { [string]: Instance } = {}
	for _, tagged in CollectionService:GetTagged("monster") do
		local host = resolveHostFromTagged(tagged)
		if host then
			local tid = readAttrChain(host, "BattleTargetId")
			if tid and out[tid] == nil then
				out[tid] = host
			end
		end
	end
	return out
end

local function collectSeedHpByTargetId(targetIds: { string }): { [string]: number }
	local out: { [string]: number } = {}
	if #targetIds == 0 then
		return out
	end
	local hostsByTarget = collectWorldHostsByTargetId()
	for _, tid in targetIds do
		local host = hostsByTarget[tid]
		if host then
			local hp = readNumberAttrChain(host, WORLD_HP_CURRENT_ATTR)
			if hp then
				out[tid] = hp
			end
		end
	end
	return out
end

persistSessionEnemyHp = function(session: any)
	if not session or not session.enemies then
		return
	end
	local hostsByTarget = collectWorldHostsByTargetId()
	for _, enemy in session.enemies do
		local host = hostsByTarget[enemy.battleTargetId]
		if host then
			host:SetAttribute(WORLD_HP_CURRENT_ATTR, enemy.hpCurrent)
			host:SetAttribute(WORLD_HP_MAX_ATTR, enemy.hpMax)
			host:SetAttribute("MonsterId", enemy.monsterId)
		end
	end
end

clearWorldTargetsSession = function(session: any)
	if not session or not session.enemies then
		return
	end
	local ids: { string } = {}
	for _, enemy in session.enemies do
		table.insert(ids, enemy.battleTargetId)
	end
	-- Must run before stripping BattleSessionId on instances: TotemBattleMutator matches on that attr to
	-- set rt.inSession = false; clearing attrs first left runtimes stuck inSession=true.
	ZoneEncounterDirector.clearTargetsSession(ids, session.battleSessionId)
	local hostsByTarget = collectWorldHostsByTargetId()
	for _, enemy in session.enemies do
		local host = hostsByTarget[enemy.battleTargetId]
		if host and host:GetAttribute("BattleSessionId") == session.battleSessionId then
			host:SetAttribute("BattleSessionId", nil)
		end
	end
end

destroySessionTargetsInWorld = function(session: any)
	if not session or not session.enemies then
		return
	end
	local ids: { string } = {}
	for _, enemy in session.enemies do
		table.insert(ids, enemy.battleTargetId)
	end
	ZoneEncounterDirector.destroyTargets(ids, session.battleSessionId)
	local hostsByTarget = collectWorldHostsByTargetId()
	for _, tid in ids do
		local host = hostsByTarget[tid]
		if host and host.Parent then
			-- TotemBattleMutator handles layered death/despawn; avoid immediate hard-destroy here.
		end
	end
end

local function collectWorldTargetIds(
	player: Player,
	startHint: {
		requestedBattleTargetId: string?,
		requestedMonsterId: string?,
		requestedTargetIds: { string }?,
		requestedZoneId: string?,
	}?
): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	if not startHint then
		return out
	end

	local hostsByTarget = collectWorldHostsByTargetId()
	local function canStartTarget(tid: string?): boolean
		if not tid or tid == "" then
			return false
		end
		local host = hostsByTarget[tid]
		if not host then
			return false
		end
		local sid = readAttrChain(host, "BattleSessionId")
		if sid and sid ~= "" then
			return false
		end
		local hpCurrent = readNumberAttrChain(host, WORLD_HP_CURRENT_ATTR)
		if typeof(hpCurrent) == "number" and hpCurrent <= 0 then
			return false
		end
		return true
	end
	local function pushTarget(tid: string?)
		if typeof(tid) ~= "string" or seen[tid] then
			return
		end
		if not canStartTarget(tid) then
			return
		end
		seen[tid] = true
		table.insert(out, tid)
	end

	local reqTarget = startHint.requestedBattleTargetId
	pushTarget(reqTarget)

	if startHint.requestedTargetIds then
		for _, tid in startHint.requestedTargetIds do
			pushTarget(tid)
			if #out >= MAX_REINFORCEMENT_DEFAULT then
				return out
			end
		end
	end

	if #out == 0 then
		local state = ZoneEncounterDirector.getEngageState(player)
		if state and state.engageReady == true and type(state.candidateTargetIds) == "table" then
			for _, tid in state.candidateTargetIds do
				pushTarget(tid)
				if #out >= MAX_REINFORCEMENT_DEFAULT then
					return out
				end
			end
		end
	end

	-- Any engaged target pulls the rest of its spawn pack (`PackId`) into the same session.
	if #out > 0 then
		local hostsNow = collectWorldHostsByTargetId()
		local packSeen: { [string]: boolean } = {}
		local idx = 1
		while idx <= #out and #out < MAX_REINFORCEMENT_DEFAULT do
			local tid = out[idx]
			idx += 1
			local h = hostsNow[tid]
			if not h then
				continue
			end
			local pid = readAttrChain(h, "PackId")
			if not pid or pid == "" or packSeen[pid] then
				continue
			end
			packSeen[pid] = true
			for _, tagged in CollectionService:GetTagged("monster") do
				local h2 = resolveHostFromTagged(tagged)
				if not h2 then
					continue
				end
				if readAttrChain(h2, "PackId") ~= pid then
					continue
				end
				local tid2 = readAttrChain(h2, "BattleTargetId")
				if tid2 and not seen[tid2] and canStartTarget(tid2) then
					seen[tid2] = true
					table.insert(out, tid2)
					if #out >= MAX_REINFORCEMENT_DEFAULT then
						break
					end
				end
			end
		end
	end
	return out
end

local function resolveKillGrantee(session: any, participantSet: { [Player]: boolean }?, contributorUserId: number?): Player
	local grantee: Player = session.player
	if contributorUserId then
		local p = Players:GetPlayerByUserId(contributorUserId)
		if p and participantSet and participantSet[p] then
			grantee = p
		end
	end
	return grantee
end

local function grantMonsterKillRewards(sessionId: string, payload: EnemyKillRewardPayload)
	local session = sessionsById[sessionId]
	if not session or session.destroyed then
		return
	end
	local grantee = resolveKillGrantee(session, participantsBySession[sessionId], payload.contributorUserId)
	local profile = ProfileServiceBootstrap.Profiles[grantee]
	if not profile then
		return
	end
	MonsterRewardGrant.applyKill(grantee, profile, payload.monsterId, payload.goldMul, payload.expMul)
end

local function destroyWorldTargetNow(battleTargetId: string, sessionId: string)
	if battleTargetId == "" then
		return
	end
	ZoneEncounterDirector.destroyTargets({ battleTargetId }, sessionId)
end

local function markWorldTargetsSession(targetIds: { string }, sessionId: string)
	if #targetIds == 0 then
		return
	end
	local targetSet: { [string]: boolean } = {}
	for _, tid in targetIds do
		targetSet[tid] = true
	end
	for _, tagged in CollectionService:GetTagged("monster") do
		local host = resolveHostFromTagged(tagged)
		if host then
			local tid = readAttrChain(host, "BattleTargetId")
			if tid and targetSet[tid] then
				host:SetAttribute("BattleSessionId", sessionId)
			end
		end
	end
	ZoneEncounterDirector.markTargetsInSession(targetIds, sessionId)
end

--- Fan slot targets around the player root (`startSession` only). Returns rows to tween.
local function computeEngageMonsterSlotLayout(
	session: any
): { { host: BasePart, endCF: CFrame, slotPos: Vector3 } }
	local char = session.player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return {}
	end
	local hostsByTarget = collectWorldHostsByTargetId()
	local targetPos = hrp.Position
	local aliveSnap: { any } = {}
	for _, enemy in session.enemies do
		if enemy.hpCurrent > 0 then
			table.insert(aliveSnap, enemy)
		end
	end
	if #aliveSnap == 0 then
		return {}
	end
	local centroid = Vector3.zero
	local nCentroid = 0
	for _, enemy in aliveSnap do
		local host = hostsByTarget[enemy.battleTargetId]
		if host and host:IsA("BasePart") then
			centroid += (host :: BasePart).Position
			nCentroid += 1
		end
	end
	local towardEnemies: Vector3? = nil
	if nCentroid > 0 then
		centroid /= nCentroid
		local flat = Vector3.new(centroid.X - targetPos.X, 0, centroid.Z - targetPos.Z)
		if flat.Magnitude >= 2 then
			towardEnemies = flat
		end
	end
	local hostList: { BasePart } = {}
	for _, enemy in aliveSnap do
		local hostAny = hostsByTarget[enemy.battleTargetId]
		if hostAny and hostAny:IsA("BasePart") and (hostAny :: BasePart).Anchored then
			table.insert(hostList, hostAny :: BasePart)
		end
	end
	if #hostList == 0 then
		return {}
	end
	local n = #hostList
	local positions = if towardEnemies
		then MonsterSlotLayout.positionsAroundRootWithForward(hrp, n, towardEnemies)
		else MonsterSlotLayout.positionsAroundRoot(hrp, n)

	--- Greedy nearest-slot: each step picks the closest unassigned (host, slot) pair (cartoony fan, minimal cross-traffic).
	local assignedHost: { [BasePart]: boolean } = {}
	local assignedSlot: { [number]: boolean } = {}
	local rows: { { host: BasePart, endCF: CFrame, slotPos: Vector3 } } = {}
	for _ = 1, n do
		local bestD = math.huge
		local bestHost: BasePart? = nil
		local bestSi: number? = nil
		for _, host in hostList do
			if not assignedHost[host] then
				for si = 1, n do
					if not assignedSlot[si] then
						local p = positions[si]
						if typeof(p) == "Vector3" then
							local d = (host.Position - (p :: Vector3)).Magnitude
							if d < bestD then
								bestD = d
								bestHost = host
								bestSi = si
							end
						end
					end
				end
			end
		end
		if bestHost == nil or bestSi == nil then
			break
		end
		assignedHost[bestHost :: BasePart] = true
		assignedSlot[bestSi :: number] = true
		local p = positions[bestSi :: number] :: Vector3
		local endCF = CFrame.lookAt(p, Vector3.new(targetPos.X, p.Y, targetPos.Z))
		table.insert(rows, { host = bestHost :: BasePart, endCF = endCF, slotPos = p })
	end
	return rows
end

local function fireInitialBattleReady(sessionId: string, player: Player, session: any)
	local battleStateUpdated = getRemote("BattleStateUpdated")
	battleStateUpdated:FireClient(player, buildSnapshotForParticipant(sessionId, player, session))
	local pend = pendingProximityWinnerBattleBySessionId[sessionId]
	if pend then
		pendingProximityWinnerBattleBySessionId[sessionId] = nil
		local snap = buildSnapshotForParticipant(sessionId, pend.player, session)
		getRemote("BattleradiusProximityWinnerBattle"):FireClient(pend.player, {
			encounterMonsterId = pend.encounterMonsterId,
			initialBattleSnapshot = snap,
		})
	end
end

--- Ease anchored hosts into fan slots; then first snapshot + optional proximity winner payload.
local function beginEngageMonsterSlotLayout(session: any, sessionId: string, player: Player)
	local rows = computeEngageMonsterSlotLayout(session)
	local function completeLayout()
		if session.destroyed then
			session._engageLayoutHoldUntilServerTime = nil
			pendingProximityWinnerBattleBySessionId[sessionId] = nil
			return
		end
		session._engageLayoutHoldUntilServerTime = nil
		fireInitialBattleReady(sessionId, player, session)
	end

	if #rows == 0 then
		completeLayout()
		return
	end

	for _, r in rows do
		r.host:SetAttribute("MonsterSlotFinalPos", r.slotPos)
	end

	session._engageLayoutHoldUntilServerTime = Workspace:GetServerTimeNow() + ENGAGE_SLOT_LAYOUT_TWEEN_SEC

	local tweenInfo = TweenInfo.new(ENGAGE_SLOT_LAYOUT_TWEEN_SEC, ENGAGE_SLOT_LAYOUT_STYLE, ENGAGE_SLOT_LAYOUT_DIR)
	local remaining = #rows
	local finalized = false
	local function finalizeOnce()
		if finalized or session.destroyed then
			return
		end
		finalized = true
		for _, r in rows do
			if r.host.Parent and r.host:IsA("BasePart") then
				r.host.CFrame = r.endCF
				r.host:SetAttribute("MonsterSlotFinalPos", r.slotPos)
			end
		end
		completeLayout()
	end

	local function oneTweenFinished()
		remaining -= 1
		if remaining <= 0 then
			finalizeOnce()
		end
	end

	for _, r in rows do
		local tw = TweenService:Create(r.host, tweenInfo, { CFrame = r.endCF })
		tw.Completed:Once(function()
			oneTweenFinished()
		end)
		tw:Play()
	end

	task.delay(ENGAGE_SLOT_LAYOUT_TWEEN_SEC + 0.2, function()
		if not finalized and not session.destroyed then
			finalizeOnce()
		end
	end)
end

local function startSession(
	player: Player,
	encounterMonsterId: string?,
	joinSessionId: string?,
	ownerKind: "player" | "party",
	ownerId: string,
	startHint: {
		requestedBattleTargetId: string?,
		requestedMonsterId: string?,
		requestedTargetIds: { string }?,
		requestedZoneId: string?,
	}?
): string?
	destroySession(player)
	if joinSessionId and joinSessionId ~= "" then
		local existing = sessionsById[joinSessionId]
		local participants = participantsBySession[joinSessionId]
		if existing and participants then
			addParticipant(joinSessionId, player, existing)
			getRemote("BattleStateUpdated"):FireClient(player, buildSnapshotForParticipant(joinSessionId, player, existing))
			return joinSessionId
		end
	end

	local sheet = BattleProfile.resolveBattleSheet(player, encounterMonsterId)
	local sessionId = ("bs_%s"):format(HttpService:GenerateGUID(false))
	local requestedTargetIds = collectWorldTargetIds(player, startHint)
	if #requestedTargetIds == 0 then
		local spawned = ZoneEncounterDirector.spawnEncounterForPlayer(
			player,
			if startHint then startHint.requestedZoneId else nil
		)
		if spawned and type(spawned.targetIds) == "table" then
			requestedTargetIds = spawned.targetIds
			if (not encounterMonsterId or encounterMonsterId == "") and typeof(spawned.monsterId) == "string" then
				encounterMonsterId = spawned.monsterId
			end
		end
	end
	if #requestedTargetIds == 0 then
		Log:warn("startSessionRejected", "Session start aborted: no zone encounter targets", {
			playerName = player.Name,
			playerId = player.UserId,
			ownerKind = ownerKind,
			ownerId = ownerId,
		})
		-- Reject startup so client tears down pre-mounted battle UI.
		getRemote("BattleSessionEnded"):FireClient(player, "no_targets", nil)
		return nil
	end
	local seedHpByTargetId = collectSeedHpByTargetId(requestedTargetIds)
	Log:info("startSessionRequest", "Resolved start-session target set", {
		playerName = player.Name,
		playerId = player.UserId,
		sessionId = sessionId,
		requestedTargetId = if startHint then startHint.requestedBattleTargetId else nil,
		requestedMonsterId = if startHint then startHint.requestedMonsterId else nil,
		resolvedTargetCount = #requestedTargetIds,
		requestedZoneId = if startHint then startHint.requestedZoneId else nil,
		targetIds = requestedTargetIds,
	})
	local session = BattleSession.new(player, catalog, sheet, {
		battleSessionId = sessionId,
		ownerKind = ownerKind,
		ownerId = ownerId,
		requestedPrimaryTargetId = if startHint then startHint.requestedBattleTargetId else nil,
		requestedPrimaryMonsterId = if startHint then startHint.requestedMonsterId else nil,
		requestedTargetIds = requestedTargetIds,
		seedHpByTargetId = seedHpByTargetId,
		onEnemyDefeated = function(payload: EnemyKillRewardPayload)
			grantMonsterKillRewards(sessionId, payload)
			destroyWorldTargetNow(payload.battleTargetId, sessionId)
		end,
	})
	do
		local ids: { string } = {}
		for _, e in session.enemies do
			table.insert(ids, e.battleTargetId)
		end
		Log:debug("startSessionEnemies", "Session enemy targets initialized", {
			sessionId = sessionId,
			targetIds = ids,
		})
	end
	markWorldTargetsSession(requestedTargetIds, sessionId)
	sessionsById[sessionId] = session
	if #requestedTargetIds > 0 then
		local zoneId = ZoneEncounterDirector.getZoneIdByTargetId(requestedTargetIds[1])
		if zoneId then
			sessionZoneIdBySession[sessionId] = zoneId
		end
	end
	addParticipant(sessionId, player, session)
	local multipliers = session:getRewardMultipliers()
	Log:info("rewardMultipliers", "Session reward multipliers computed", {
		playerName = player.Name,
		playerId = player.UserId,
		sessionId = sessionId,
		goldGain = multipliers.goldGain,
		expGain = multipliers.expGain,
	})

	beginEngageMonsterSlotLayout(session, sessionId, player)
	return sessionId
end

local function pushIfNeeded(player: Player, session: any, dt: number, seqBefore: number)
	sincePush[player] = (sincePush[player] or 0) + dt
	local due = sincePush[player] >= PUSH_INTERVAL
	if session.seq ~= seqBefore or due then
		if due then
			sincePush[player] = 0
		end
		local sid = sessionByPlayer[player]
		if sid and sid ~= "" then
			getRemote("BattleStateUpdated"):FireClient(player, buildSnapshotForParticipant(sid, player, session))
		else
			getRemote("BattleStateUpdated"):FireClient(player, session:buildSnapshot())
		end
	end
end

buildSnapshotForParticipant = function(sessionId: string, player: Player, session: any): any
	local snapshot = session:buildSnapshot()
	local participants = participantsBySession[sessionId]
	if not participants then
		return snapshot
	end
	local allyUserIds: { number } = {}
	for p, _ in pairs(participants) do
		if p ~= player then
			table.insert(allyUserIds, p.UserId)
		end
	end
	if #allyUserIds > 0 then
		snapshot.allyUserIds = allyUserIds
	end
	return snapshot
end

local function tryApplyReinforcements(sessionId: string, session: any)
	return
end

local function start()
	local janitor = Janitor.new()

	local battleEnterTest = getRemote("BattleEnterTest")
	local battleExitTest = getRemote("BattleExitTest")
	local battlePlayCard = getRemote("BattlePlayCard")
	local battleSwitchSummon = getRemote("BattleSwitchSummon")
	local battleCastSpell = getRemote("BattleCastSpell")
	local battleStateUpdated = getRemote("BattleStateUpdated")

	janitor:Add(
		battleEnterTest.OnServerEvent:Connect(function(player: Player, encounterMonsterId: any, joinOrOwner: any)
			local joinSessionIdEarly: string? = nil
			if typeof(joinOrOwner) == "table" then
				local t0 = joinOrOwner :: { [string]: any }
				if typeof(t0.joinSessionId) == "string" and t0.joinSessionId ~= "" then
					joinSessionIdEarly = t0.joinSessionId
				end
			end
			if not joinSessionIdEarly then
				local nowReq = os.clock()
				local prevReq = lastEngageRequestAt[player]
				if prevReq and nowReq - prevReq < ENGAGE_REQUEST_COOLDOWN then
					return
				end
				lastEngageRequestAt[player] = nowReq
			end

			local id: string? = nil
			if typeof(encounterMonsterId) == "string" and encounterMonsterId ~= "" then
				id = encounterMonsterId
			end
			local joinSessionId: string? = nil
			local ownerKind: "player" | "party" = "player"
			local ownerId = tostring(player.UserId)
			local startHint = nil :: {
				requestedBattleTargetId: string?,
				requestedMonsterId: string?,
				requestedTargetIds: { string }?,
				requestedZoneId: string?,
			}?
			if typeof(joinOrOwner) == "table" then
				local t = joinOrOwner :: { [string]: any }
				if typeof(t.joinSessionId) == "string" and t.joinSessionId ~= "" then
					joinSessionId = t.joinSessionId
				end
				if t.ownerKind == "party" and typeof(t.ownerId) == "string" and t.ownerId ~= "" then
					ownerKind = "party"
					ownerId = t.ownerId
				end
				local rawTarget = t.requestedBattleTargetId
				local rawMonster = t.requestedMonsterId
				local rawTargetIds = t.requestedTargetIds
				local rawZoneId = t.requestedZoneId
				local hintTarget = nil :: string?
				local hintMonster = nil :: string?
				local hintZoneId = nil :: string?
				if typeof(rawTarget) == "string" and #rawTarget >= 3 and #rawTarget <= 128 then
					if string.match(rawTarget, "^[%w_%-]+$") then
						hintTarget = rawTarget
					end
				end
				if typeof(rawMonster) == "string" and #rawMonster >= 3 and #rawMonster <= 128 then
					if string.match(rawMonster, "^[%w_%-]+$") then
						hintMonster = rawMonster
					end
				end
				if typeof(rawZoneId) == "string" and #rawZoneId >= 3 and #rawZoneId <= 128 then
					if string.match(rawZoneId, "^[%w_%-]+$") then
						hintZoneId = rawZoneId
					end
				end
				local hintTargetIds = nil :: { string }?
				if type(rawTargetIds) == "table" then
					local ids: { string } = {}
					for _, v in rawTargetIds do
						if typeof(v) == "string" and #v >= 3 and #v <= 128 and string.match(v, "^[%w_%-]+$") then
							table.insert(ids, v)
						end
						if #ids >= MAX_REINFORCEMENT_DEFAULT then
							break
						end
					end
					if #ids > 0 then
						hintTargetIds = ids
					end
				end
				if hintTarget or hintMonster or hintTargetIds or hintZoneId then
					startHint = {
						requestedBattleTargetId = hintTarget,
						requestedMonsterId = hintMonster,
						requestedTargetIds = hintTargetIds,
						requestedZoneId = hintZoneId,
					}
				end
			end
			startSession(player, id, joinSessionId, ownerKind, ownerId, startHint)
		end),
		"Disconnect"
	)

	janitor:Add(
		battleExitTest.OnServerEvent:Connect(function(player: Player)
			destroySession(player)
		end),
		"Disconnect"
	)

	janitor:Add(
		battleSwitchSummon.OnServerEvent:Connect(function(player: Player, requestId: any, targetSummonId: any)
			local switchLog = Log:withContext({
				playerName = player.Name,
				playerId = player.UserId,
				requestId = requestId,
				rawTargetSummonId = targetSummonId,
			})
			local isSlotIndex = typeof(targetSummonId) == "number"
			local isStringTarget = typeof(targetSummonId) == "string"
			if typeof(requestId) ~= "string" or (not isSlotIndex and not isStringTarget) then
				switchLog:warn("summonSwitchRejected", "Switch ignored: bad payload types", {
					requestIdType = typeof(requestId),
					targetType = typeof(targetSummonId),
				})
				return
			end

			local sid = sessionByPlayer[player]
			local session = if sid then sessionsById[sid] else nil
			if session and not session.destroyed then
				if not sid or not (participantsBySession[sid] and participantsBySession[sid][player]) then
					switchLog:warn("summonSwitchRejected", "Switch ignored: player is not a participant", {
						sessionId = sid,
					})
					return
				end
				if session.player ~= player then
					switchLog:warn("summonSwitchRejected", "Switch ignored: only owner can switch", {
						sessionId = sid,
					})
					return
				end
				local activeSummonDown = battleActiveSummonIsDown(session)
				local cooldownLocksManualSwitch = not SummonSwitchCooldown.canSwitchNow(player) and not activeSummonDown
				local deathPromotedCdBypass =
					cooldownLocksManualSwitch and SummonSwitchCooldown.peekDeathPromoteManualBypassPending(player)
				if cooldownLocksManualSwitch and not deathPromotedCdBypass then
					switchLog:warn("summonSwitchRejected", "Switch ignored: global cooldown active", {
						sessionId = sid,
					})
					return
				end

				local entityId: string?
				if isSlotIndex then
					local slot = math.floor(targetSummonId + 0.5)
					entityId = resolveInBattleSwitchEntityIdBySlot(session, slot)
					switchLog = switchLog:withContext({
						targetSlot = slot,
					})
				else
					entityId = resolveInBattleSwitchEntityId(session, targetSummonId)
				end
				if not entityId or entityId == "" then
					switchLog:warn("summonSwitchRejected", "Switch ignored: slot/target could not resolve to eligible entity", {
						sessionId = sid,
					})
					return
				end
				local prevActiveEntityId = session.activeSummonEntityId
				local result = SummonEquipService.trySwitchActiveEntity(session, entityId)
				if result.ok then
					--- Consume one-shot bypass whenever it applies (whether CD required it); avoids granting a stray free switch later.
					if SummonSwitchCooldown.peekDeathPromoteManualBypassPending(player) then
						SummonSwitchCooldown.consumeDeathPromoteManualBypassPending(player)
					end
					SummonSwitchCooldown.noteSuccessfulSwitch(player)
					local activeRow = session.summonById[session.activeSummonEntityId]
					local activeDef = if activeRow and type(activeRow.summonDefId) == "string" then activeRow.summonDefId else "?"
					--- Active def → profile mirror is handled in **`SummonEquipService.trySwitchActiveEntity`** so both
					--- manual F switches and KO auto-promote (`SummonDeathService`) write `Battle.activeSummonId` and
					--- push `SummonRosterSync` through the same chokepoint.
					switchLog:info("summonSwitchApplied", "Battle summon switch succeeded", {
						sessionId = sid,
						targetSummonEntityId = entityId,
						activeSummonEntityId = session.activeSummonEntityId,
						activeSummonDefId = activeDef,
						energyAfterSwitch = session.currentEnergy,
					})
					SummonWorldVisuals.logBattleOrbTrace(player, session, "after_trySwitch_before_visual_sync", activeDef)
					SummonWorldVisuals.syncCompanionVisualNow(player)
					markCompanionSwitchTransition(player, false, false)
					SummonWorldVisuals.logBattleOrbTrace(player, session, "after_visual_sync", activeDef)
					--- Same idea as `overworld summon active ->` so Studio output clearly ties battle switch to profile def + world orb attrs.
					local orbSummary = SummonWorldVisuals.getCompanionOrbAttrSummary(player)
					switchLog:debugSensitive("summonSwitchOrbSync", "Companion orb synced after battle summon switch", {
						sessionId = sid,
						activeSummonDefId = activeDef,
						orbSummary = if orbSummary then orbSummary else "(no orb part yet)",
					})
					local orb = findPlayerCompanionOrb(player)
					local summonWorldCenter: Vector3? = if orb then orb.Position else nil
					switchLog:debug("summonSwitchVfxQueued", "Queued summon switch VFX event (battle)", {
						sessionId = sid,
						vfxSetId = SUMMON_SWITCH_VFX_SET_ID,
						sourcePath = SUMMON_SWITCH_VFX_SOURCE_PATH,
						resolvedSummonEntityId = session.activeSummonEntityId,
						hasWorldCenter = summonWorldCenter ~= nil,
					})
					fireBattleSkillVfxToAllClients({
						battleSessionId = sid,
						vfxSetId = SUMMON_SWITCH_VFX_SET_ID,
						targetType = "ally",
						sourcePath = SUMMON_SWITCH_VFX_SOURCE_PATH,
						includeTrail = false,
						parentToSummonOrb = true,
						resolvedTargetKind = "ally",
						resolvedAllyUserId = player.UserId,
						resolvedAllyIsHumanoid = false,
						resolvedAllyWorldCenter = summonWorldCenter,
						resolvedSummonEntityId = session.activeSummonEntityId,
					})
					emitBattleDebugEvent(player, "summon_switch_applied", {
						sessionId = sid,
						requestId = requestId,
						fromSummonEntityId = prevActiveEntityId,
						toSummonEntityId = session.activeSummonEntityId,
						targetSummonEntityId = entityId,
						activeSummonDefId = activeDef,
						switchSeq = session.switchSeq,
						energyAfterSwitch = session.currentEnergy,
					})
					battleStateUpdated:FireClient(player, buildSnapshotForParticipant(sid, player, session))
				else
					switchLog:warn("summonSwitchRejected", "Battle summon switch rejected by session", {
						sessionId = sid,
						reason = result.reason,
						targetSummonEntityId = entityId,
					})
					emitBattleDebugEvent(player, "summon_switch_rejected", {
						sessionId = sid,
						requestId = requestId,
						targetSummonEntityId = entityId,
						reason = result.reason,
						activeSummonEntityId = session.activeSummonEntityId,
						switchSeq = session.switchSeq,
					})
				end
				return
			end

			--- No battle session: `targetSummonId` must be a summon **def** id (`summon_*`) or server-side cycle token.
			local oobTargetDefId = targetSummonId
			if targetSummonId == "__cycle_next__" then
				local nextDef = resolveOverworldNextSummonDefId(player)
				if not nextDef then
					switchLog:warn("summonSwitchRejected", "Overworld cycle-next could not resolve loadout target")
					return
				end
				oobTargetDefId = nextDef
			end
			if not tryOverworldSummonSwitch(player, oobTargetDefId) then
				--- Reasons are logged inside `tryOverworldSummonSwitch` (no-op / loadout / unknown / no profile).
			else
				SummonWorldVisuals.syncCompanionVisualNow(player)
				local profPushOw = ProfileServiceBootstrap.Profiles[player]
				if profPushOw then
					SummonRosterSync.push(player, profPushOw)
				end
				markCompanionSwitchTransition(player, false, false)
				local orb = findPlayerCompanionOrb(player)
				local summonEntityId: string? = nil
				local summonWorldCenter: Vector3? = nil
				if orb then
					summonWorldCenter = orb.Position
					local rawEntityId = orb:GetAttribute("SummonEntityId")
					if typeof(rawEntityId) == "string" and rawEntityId ~= "" then
						summonEntityId = rawEntityId
					elseif typeof(rawEntityId) == "number" then
						summonEntityId = tostring(rawEntityId)
					end
				end
				switchLog:debug("summonSwitchVfxQueued", "Queued summon switch VFX event (overworld)", {
					vfxSetId = SUMMON_SWITCH_VFX_SET_ID,
					sourcePath = SUMMON_SWITCH_VFX_SOURCE_PATH,
					resolvedSummonEntityId = summonEntityId,
					hasWorldCenter = summonWorldCenter ~= nil,
				})
				fireBattleSkillVfxToAllClients({
					vfxSetId = SUMMON_SWITCH_VFX_SET_ID,
					targetType = "ally",
					sourcePath = SUMMON_SWITCH_VFX_SOURCE_PATH,
					includeTrail = false,
					parentToSummonOrb = true,
					resolvedTargetKind = "ally",
					resolvedAllyUserId = player.UserId,
					resolvedAllyIsHumanoid = false,
					resolvedAllyWorldCenter = summonWorldCenter,
					resolvedSummonEntityId = summonEntityId,
				})
			end
		end),
		"Disconnect"
	)

	janitor:Add(
		battlePlayCard.OnServerEvent:Connect(function(player: Player, requestId: any, cardInstanceId: any, targetRequestRaw: any)
			if typeof(requestId) ~= "string" or typeof(cardInstanceId) ~= "string" then
				return
			end
			local now = os.clock()
			local last = lastPlayAt[player]
			if last and now - last < PLAY_COOLDOWN then
				return
			end
			lastPlayAt[player] = now

			local sid = sessionByPlayer[player]
			local session = if sid then sessionsById[sid] else nil
			if not session or session.destroyed then
				return
			end
			if not sid or not (participantsBySession[sid] and participantsBySession[sid][player]) then
				return
			end

			local normalizedTargetRequest = BattleTargetResolver.normalizeRequest(targetRequestRaw)
			if not normalizedTargetRequest then
				return
			end
			local result =
				session:tryPlayCard(cardInstanceId, normalizedTargetRequest, player.UserId, player, participantsBySession[sid])
			if result.ok then
				battleStateUpdated:FireClient(player, buildSnapshotForParticipant(sid, player, session))
			else
				Log:warn("playCardRejected", "Battle play card request rejected", {
					playerName = player.Name,
					playerId = player.UserId,
					requestId = requestId,
					sessionId = sid,
					reason = result.reason,
				})
			end
		end),
		"Disconnect"
	)

	janitor:Add(
		battleCastSpell.OnServerEvent:Connect(function(player: Player, requestId: any, spellId: any)
			if typeof(requestId) ~= "string" or typeof(spellId) ~= "string" then
				return
			end
			local now = os.clock()
			local last = lastPlayAt[player]
			if last and now - last < PLAY_COOLDOWN then
				return
			end
			lastPlayAt[player] = now

			local sid = sessionByPlayer[player]
			local session = if sid then sessionsById[sid] else nil
			if not session or session.destroyed then
				return
			end
			if not sid or not (participantsBySession[sid] and participantsBySession[sid][player]) then
				return
			end

			local result = session:tryCastSpell(spellId, player.UserId)
			if result.ok then
				battleStateUpdated:FireClient(player, buildSnapshotForParticipant(sid, player, session))
			else
				Log:warn("castSpellRejected", "Battle cast spell request rejected", {
					playerName = player.Name,
					playerId = player.UserId,
					requestId = requestId,
					sessionId = sid,
					spellId = spellId,
					reason = result.reason,
				})
			end
		end),
		"Disconnect"
	)

	local battleHeartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		for sid, session in pairs(sessionsById) do
			if not session.destroyed then
				local skipSessionTick = false
				local zoneId = sessionZoneIdBySession[sid]
				if zoneId then
					local tetherIds: { string } = {}
					local hasLiveEnemy = false
					for _, enemy in session.enemies do
						if enemy.hpCurrent > 0 then
							hasLiveEnemy = true
							table.insert(tetherIds, enemy.battleTargetId)
						end
					end
					if hasLiveEnemy
						and not ZoneEncounterDirector.isPlayerWithinZoneRange(session.player, zoneId, tetherIds)
					then
						endSession(sid, "escape")
						skipSessionTick = true
					end
				end
				if not skipSessionTick then
					local holdUntil = session._engageLayoutHoldUntilServerTime
					local layoutHold = typeof(holdUntil) == "number" and Workspace:GetServerTimeNow() < holdUntil
					local seqBefore = session.seq
					if not layoutHold then
						session:update(dt)
					end
					local nowTs = Workspace:GetServerTimeNow()
					local orbSyncHint = session.consumeDeferredOrbSync and session:consumeDeferredOrbSync()
					if orbSyncHint == "quiet" then
						SummonWorldVisuals.syncCompanionVisualNow(session.player)
						--- Rosters that wipe (`collapseHand`) may still retain a KO orb hold (**`recoverActiveSummonIfDeadAfterDamage`**) — bump transition with **`OutgoingDead`** so **`SummonVisualSmoother`** uses death fade timings (vs instant bench switch-out).
						local holdUntil = session._deathPromoteOrbPresentationAtServerTime
						local holdEnt = session._companionOrbHoldPresentSummonEntityId
						local inDeathHoldFade = typeof(holdUntil) == "number" and typeof(holdEnt) == "string" and holdEnt ~= ""
							and nowTs < holdUntil
						markCompanionSwitchTransition(session.player, inDeathHoldFade == true, false)
					end
					if session.consumeDeathPromoteOrbPresentation and session:consumeDeathPromoteOrbPresentation(nowTs) then
						SummonWorldVisuals.syncCompanionVisualNow(session.player)
						markCompanionSwitchTransition(
							session.player,
							true,
							battleSessionEligibleForDeferredSwitchBurst(session)
						)
					end
					tryApplyReinforcements(sid, session)
					local participants = participantsBySession[sid]
					if participants and not layoutHold then
						for p, _ in pairs(participants) do
							pushIfNeeded(p, session, dt, seqBefore)
						end
					end
					if not layoutHold then
						persistSessionEnemyHp(session)
					end
					if session:isCleared() then
						endSession(sid, "victory")
					elseif session.playerDefeated then
						local ids: { string } = {}
						for _, enemy in session.enemies do
							if enemy.hpCurrent > 0 then
								table.insert(ids, enemy.battleTargetId)
							end
						end
						if #ids > 0 then
							ZoneEncounterDirector.markTargetsPendingEscape(ids, DEFEAT_ESCAPE_DELAY_SEC, sid)
						end
						endSession(sid, "defeat")
					end
				end
			end
		end
	end)
	janitor:Add(battleHeartbeatConn, "Disconnect")

	janitor:Add(
		Players.PlayerRemoving:Connect(function(player: Player)
			handleDisconnect(player)
			lastPlayAt[player] = nil
			lastEngageRequestAt[player] = nil
			SummonSwitchCooldown.clearPlayer(player)
		end),
		"Disconnect"
	)

	SummonWorldVisuals.configure({
		eachBattleSession = function(cb: (string, any) -> ())
			for sid, sess in pairs(sessionsById) do
				cb(sid, sess)
			end
		end,
		isPlayerInBattle = function(p: Player): boolean
			return sessionByPlayer[p] ~= nil
		end,
		getBattleSessionForPlayer = function(p: Player): any?
			local sid = sessionByPlayer[p]
			if sid then
				return sessionsById[sid]
			end
			return nil
		end,
	})
	SummonWorldVisuals.start()

	ProximityBattleBridge.tryStartSessionFromRadiusSpawn = function(winner: Player, encounterMonsterId: string?, startHint: any): string?
		local sid = startSession(winner, encounterMonsterId, nil, "player", tostring(winner.UserId), startHint)
		if sid and sid ~= "" then
			pendingProximityWinnerBattleBySessionId[sid] = {
				player = winner,
				encounterMonsterId = encounterMonsterId,
			}
		end
		return sid
	end
	ProximityBattleBridge.isPlayerInBattle = function(player: Player): boolean
		return sessionByPlayer[player] ~= nil
	end
	ProximityBattleBridge.buildSnapshotForWinner = function(sessionId: string, winner: Player): any
		local session = sessionsById[sessionId]
		if not session or session.destroyed then
			return nil
		end
		return buildSnapshotForParticipant(sessionId, winner, session)
	end
	ProximityBattleBridge.getBattleSessionForPlayer = function(p: Player): any?
		local sid = sessionByPlayer[p]
		if sid then
			return sessionsById[sid]
		end
		return nil
	end
	ProximityBattleBridge.pushBattleStateForPlayer = function(p: Player)
		local sid = sessionByPlayer[p]
		if not sid then
			return
		end
		local session = sessionsById[sid]
		if not session or session.destroyed then
			return
		end
		battleStateUpdated:FireClient(p, buildSnapshotForParticipant(sid, p, session))
	end
	ProximityBattleBridge.markCompanionSwitchTransition = markCompanionSwitchTransition

	_keepJanitor = janitor
end

return {
	start = start,
}
