--[[
	Battle test remotes, per-player BattleSession, Heartbeat replication.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local HttpService = game:GetService("HttpService")

local ServerRoot = script.Parent.Parent
local ProfileServiceBootstrap = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService"))
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local BattleSession = require(script.Parent:WaitForChild("BattleSession"))
local CardCatalog = require(script.Parent:WaitForChild("Cards"):WaitForChild("CardCatalog"))
local BattleProfile = require(script.Parent:WaitForChild("BattleProfile"))
local MonsterRewardGrant = require(script.Parent:WaitForChild("Monsters"):WaitForChild("MonsterRewardGrant"))
local ZoneEncounterDirector = require(script.Parent:WaitForChild("ZoneEncounterDirector"))
local ProximityBattleBridge = require(script.Parent:WaitForChild("ProximityBattleBridge"))
local ReinforcementSelector = require(script.Parent:WaitForChild("Monsters"):WaitForChild("ReinforcementSelector"))
local BattleTargetResolver = require(script.Parent:WaitForChild("Targeting"):WaitForChild("TargetResolver"))
local SummonWorldVisuals = require(script.Parent:WaitForChild("SummonWorldVisuals"))
local SummonSwitchCooldown = require(script.Parent:WaitForChild("SummonSwitchCooldown"))

local PUSH_INTERVAL = 0.12
local PLAY_COOLDOWN = 0.15
--- Throttle repeated BattleEnterTest (world Engage); party joins pass `joinSessionId` and skip this.
local ENGAGE_REQUEST_COOLDOWN = 2.5
local WORLD_HP_CURRENT_ATTR = "BattleHpCurrent"
local WORLD_HP_MAX_ATTR = "BattleHpMax"
local MAX_REINFORCEMENT_DEFAULT = 6
local REINFORCEMENT_EVAL_PERIOD = 0.35
--- World monsters patrol during this window before escape expiry destroys their host.
local DEFEAT_ESCAPE_DELAY_SEC = 8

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
local _keepJanitor: any = nil
local persistSessionEnemyHp: (session: any) -> ()
local clearWorldTargetsSession: (session: any) -> ()
local destroySessionTargetsInWorld: (session: any) -> ()
local buildSnapshotForParticipant: (sessionId: string, player: Player, session: any) -> any

local function getRemote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(name) :: RemoteEvent
end

--- Outside battle: set profile `activeSummonId` (no energy — battle session owns energy).
local function tryOverworldSummonSwitch(player: Player, summonDefId: string): boolean
	if typeof(summonDefId) ~= "string" or summonDefId == "" then
		warn("[BattleNetwork] overworld switch: bad summon id", player.Name, typeof(summonDefId))
		return false
	end
	if not SummonDefs.get(summonDefId) then
		warn("[BattleNetwork] overworld switch: unknown summon def", player.Name, summonDefId)
		return false
	end
	local sheet = BattleProfile.resolveBattleSheet(player, nil)
	local loadout = sheet.summonLoadoutIds
	if type(loadout) ~= "table" then
		warn("[BattleNetwork] overworld switch: no loadout", player.Name)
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
		warn("[BattleNetwork] overworld switch: not in loadout", player.Name, summonDefId)
		return false
	end
	if sheet.activeSummonId == summonDefId then
		print(
			("[BattleNetwork] overworld switch: no-op — profile already has activeSummonId=%s (client sent same def)"):format(
				summonDefId
			),
			player.Name
		)
		return false
	end
	if not SummonSwitchCooldown.canSwitchNow(player) then
		warn("[BattleNetwork] overworld switch: on global summon switch cooldown", player.Name)
		return false
	end
	local profile = ProfileServiceBootstrap.Profiles[player]
	if not profile then
		warn("[BattleNetwork] overworld switch: no profile", player.Name)
		return false
	end
	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		battle = {}
		profile.Data.Battle = battle
	end
	battle.activeSummonId = summonDefId
	SummonSwitchCooldown.noteSuccessfulSwitch(player)
	print(("[BattleNetwork] overworld summon active -> %s (%s)"):format(player.Name, summonDefId))
	return true
end

--- In battle, `BattleSwitchSummon` may send a **summon entity id** (`sum_...`) or the same **def id** (`summon_*`) used overworld.
local function resolveInBattleSwitchEntityId(session: any, rawId: string): string?
	if type(session.summonById) == "table" and (session.summonById :: { [string]: any })[rawId] then
		return rawId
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

local function endSession(sessionId: string, reason: string)
	local session = sessionsById[sessionId]
	if not session then
		return
	end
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
		end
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
	local now = workspace:GetServerTimeNow()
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
	-- set rt.inSession = false and resume patrol; clearing attrs first left runtimes stuck inSession=true.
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
		warn("[BattleNetwork] startSession aborted: no zone encounter targets")
		-- Reject startup so client tears down pre-mounted battle UI.
		getRemote("BattleSessionEnded"):FireClient(player, "no_targets", nil)
		return nil
	end
	local seedHpByTargetId = collectSeedHpByTargetId(requestedTargetIds)
	print(
		"[BattleNetwork] startSession hint",
		player.Name,
		"reqTarget=",
		if startHint then tostring(startHint.requestedBattleTargetId) else "nil",
		"reqMonster=",
		if startHint then tostring(startHint.requestedMonsterId) else "nil",
		"resolvedCount=",
		#requestedTargetIds,
		"zone=",
		if startHint then tostring(startHint.requestedZoneId) else "nil"
	)
	for i, tid in requestedTargetIds do
		print(("[BattleNetwork] resolved target #%d: %s"):format(i, tid))
	end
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
		print("[BattleNetwork] session enemies", sessionId, table.concat(ids, ","))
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
	print(
		"[BattleNetwork] reward multipliers",
		player.Name,
		("gold=%.2f exp=%.2f"):format(multipliers.goldGain, multipliers.expGain)
	)

	local battleStateUpdated = getRemote("BattleStateUpdated")
	-- Opening hand + starters: see BattleSession + Devlog Battle-Starter-Tuning.md
	battleStateUpdated:FireClient(player, buildSnapshotForParticipant(sessionId, player, session))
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

local function alignSessionEnemiesToPlayerSlots(session: any)
	local char = session.player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return
	end
	local hostsByTarget = collectWorldHostsByTargetId()
	local targetPos = hrp.Position
	for _, enemy in session.enemies do
		local host = hostsByTarget[enemy.battleTargetId]
		if enemy.hpCurrent > 0 and host and host:IsA("BasePart") and host.Anchored then
			local p = host.Position
			local lookAt = Vector3.new(targetPos.X, p.Y, targetPos.Z)
			host.CFrame = CFrame.lookAt(p, lookAt)
		end
	end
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
			if typeof(requestId) ~= "string" or typeof(targetSummonId) ~= "string" then
				warn("[BattleNetwork] switch ignored: bad payload types", player.Name)
				return
			end

			local sid = sessionByPlayer[player]
			local session = if sid then sessionsById[sid] else nil
			if session and not session.destroyed then
				if not sid or not (participantsBySession[sid] and participantsBySession[sid][player]) then
					warn("[BattleNetwork] switch ignored: player not participant", player.Name, requestId)
					return
				end
				if session.player ~= player then
					warn("[BattleNetwork] switch ignored: only owner can switch", player.Name, requestId)
					return
				end
				if not SummonSwitchCooldown.canSwitchNow(player) then
					warn("[BattleNetwork] switch ignored: global summon switch cooldown", player.Name, requestId)
					return
				end

				local entityId = resolveInBattleSwitchEntityId(session, targetSummonId) or targetSummonId
				local result = session:trySwitchSummon(entityId)
				if result.ok then
					SummonSwitchCooldown.noteSuccessfulSwitch(player)
					local activeRow = session.summonById[session.activeSummonEntityId]
					local activeDef = if activeRow and type(activeRow.summonDefId) == "string" then activeRow.summonDefId else "?"
					print(
						("[BattleNetwork] summon switch success player=%s target=%s active=%s def=%s energy=%d"):format(
							player.Name,
							entityId,
							tostring(session.activeSummonEntityId),
							activeDef,
							session.currentEnergy
						)
					)
					SummonWorldVisuals.logBattleOrbTrace(player, session, "after_trySwitch_before_visual_sync", activeDef)
					SummonWorldVisuals.syncCompanionVisualNow(player)
					SummonWorldVisuals.logBattleOrbTrace(player, session, "after_visual_sync", activeDef)
					--- Same idea as `overworld summon active ->` so Studio output clearly ties battle switch to profile def + world orb attrs.
					local orbSummary = SummonWorldVisuals.getCompanionOrbAttrSummary(player)
					print(
						("[BattleNetwork] battle summon active -> %s (%s) | companion_orb %s"):format(
							player.Name,
							activeDef,
							if orbSummary then orbSummary else "(no orb part yet)"
						)
					)
					battleStateUpdated:FireClient(player, buildSnapshotForParticipant(sid, player, session))
				else
					warn("[BattleNetwork] summon switch rejected:", player.Name, result.reason, requestId, "raw=", targetSummonId)
				end
				return
			end

			--- No battle session: `targetSummonId` must be a summon **def** id (`summon_*`).
			if not tryOverworldSummonSwitch(player, targetSummonId) then
				--- Reasons are logged inside `tryOverworldSummonSwitch` (no-op / loadout / unknown / no profile).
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
				warn("[BattleNetwork] play rejected:", player.Name, result.reason, requestId)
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
				warn("[BattleNetwork] spell rejected:", player.Name, result.reason, requestId, spellId)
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
					local seqBefore = session.seq
					session:update(dt)
					tryApplyReinforcements(sid, session)
					alignSessionEnemiesToPlayerSlots(session)
					local participants = participantsBySession[sid]
					if participants then
						for p, _ in pairs(participants) do
							pushIfNeeded(p, session, dt, seqBefore)
						end
					end
					persistSessionEnemyHp(session)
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
		return startSession(winner, encounterMonsterId, nil, "player", tostring(winner.UserId), startHint)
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

	_keepJanitor = janitor
end

return {
	start = start,
}
