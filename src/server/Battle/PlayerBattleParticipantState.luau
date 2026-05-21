--!strict
--[[
	Server-side policy for cross-cutting player battle extras that are **not** core `BattleSession` sim loops:

	1. **Summon belt vitality** — KO companions **stay on the belt** (`summonLoadoutIds` order preserved).
	   End-of-session writes **`Battle.summonHpCurrentByDefId`** so overworld/companion avoids activating a dead slot.
	   **`pickCompanionActiveSummonDef`** assigns **`activeSummonId`** to the first belt entry with effective HP > 0.
	   Fountain revive restores HP via **`reviveBeltSummonVitalityToFull`**; **`SummonEquipService.equipCompanionAfterVitalityRefresh`** then picks **`activeSummonId`**.
	2. **Skill / spell lock** — stun/CC drives `BattleSession._playerSkillSpellLockUntilServerTime`; **`tryCastSpell`** and **skill cards** reject until it passes.

	Arm locks: **`armSkillSpellLockForSeconds`**, **`armSkillSpellLockUntil`**, or set **`session._playerSkillSpellLockUntilServerTime`** yourself.

	Session combat simulation stays in **`BattleSession`**; this module is persistence + rejection gates only.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerRoot = script.Parent.Parent
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))
local Log = DebugLog.scope("PlayerBattleParticipantState")

local PlayerBattleParticipantState = {}

export type AnySession = any

--- Mirror **`Battle.playerBattleHp*`** onto the live character so client **`syncHumanoidHpToStore`** matches session persistence after battle.
function PlayerBattleParticipantState.applyPlayerBattleHpToHumanoid(player: Player, hpCurrent: number, hpMax: number)
	local maxHp = math.max(1, math.floor(hpMax + 0.5))
	local cur = math.clamp(math.floor(hpCurrent + 0.5), 0, maxHp)
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildWhichIsA("Humanoid")
	if not hum then
		return
	end
	hum.MaxHealth = maxHp
	hum.Health = cur
end

local function summonDefMaxHpFloor(summonDefId: string): number
	local sdef = SummonDefs.get(summonDefId)
	if not sdef then
		return 0
	end
	local hpM = (sdef :: any).combatHpMax
	return if type(hpM) == "number" then math.max(1, math.floor(hpM)) else 100
end

--- Stored HP for overworld/active gating; **nil vitality table** ⇒ treat every known def as combat-alive (pre-vitality saves).
function PlayerBattleParticipantState.summonDefCombatHpEffective(battle: any, summonDefId: string): number
	if type(summonDefId) ~= "string" or summonDefId == "" or not SummonDefs.get(summonDefId) then
		return 0
	end
	local vit = battle.summonHpCurrentByDefId
	if type(vit) ~= "table" then
		return summonDefMaxHpFloor(summonDefId)
	end
	local stored = vit[summonDefId]
	if type(stored) ~= "number" then
		return summonDefMaxHpFloor(summonDefId)
	end
	return math.clamp(math.floor(stored), 0, summonDefMaxHpFloor(summonDefId))
end

function PlayerBattleParticipantState.summonDefCombatAlive(battle: any, summonDefId: string): boolean
	return PlayerBattleParticipantState.summonDefCombatHpEffective(battle, summonDefId) > 0
end

local function pruneSummonVitalityToLoadout(battle: any)
	local vitAny = battle.summonHpCurrentByDefId
	if type(vitAny) ~= "table" then
		return
	end
	local vit = vitAny :: { [string]: any }
	local loadout = battle.summonLoadoutIds
	if type(loadout) ~= "table" then
		battle.summonHpCurrentByDefId = nil
		return
	end
	local keep: { [string]: boolean } = {}
	for _, idAny in loadout do
		if type(idAny) == "string" and idAny ~= "" then
			keep[idAny] = true
		end
	end
	for k in vit do
		if not keep[k] then
			vit[k] = nil
		end
	end
end

--- First **`summonLoadoutIds`** entry with effective combat HP > 0, else **`""`**.
function PlayerBattleParticipantState.pickCompanionActiveSummonDef(battle: any): string
	if type(battle) ~= "table" then
		return ""
	end
	local loadout = battle.summonLoadoutIds
	if type(loadout) ~= "table" or #loadout == 0 then
		battle.activeSummonId = ""
		return ""
	end
	for _, idAny in loadout do
		local id = idAny
		if type(id) == "string" and id ~= "" and PlayerBattleParticipantState.summonDefCombatAlive(battle, id) then
			battle.activeSummonId = id
			return id
		end
	end
	battle.activeSummonId = ""
	return ""
end

--- Full **`combatHpMax`** vitality for belt defs only (**`summonHpCurrentByDefId`**).
--- Does **not** pick **`activeSummonId`** — use **`SummonEquipService.equipCompanionAfterVitalityRefresh`** (e.g. from **`SummonReviveService`**).
function PlayerBattleParticipantState.reviveBeltSummonVitalityToFull(battle: any): boolean
	if type(battle) ~= "table" then
		return false
	end
	battle.summonLoadoutExplicitlyEmpty = nil
	local loadout = battle.summonLoadoutIds
	if type(loadout) ~= "table" or #loadout == 0 then
		return false
	end
	local nextVit: { [string]: number } = {}
	for _, idAny in loadout do
		local id = idAny
		if type(id) == "string" and id ~= "" and SummonDefs.get(id) then
			local hpMax = summonDefMaxHpFloor(id)
			if hpMax > 0 then
				nextVit[id] = hpMax
			end
		end
	end
	if next(nextVit) == nil then
		return false
	end
	battle.summonHpCurrentByDefId = nextVit
	return true
end

--[[-------------------------------------------------------------------------
  Summon belt persistence / merges
---------------------------------------------------------------------------]]

function PlayerBattleParticipantState.mergeSavedSummonVitality(battleScratchFromProfile: any, baseScratch: any)
	if type(battleScratchFromProfile) ~= "table" or type(baseScratch) ~= "table" then
		return
	end
	local incoming = battleScratchFromProfile.summonHpCurrentByDefId
	if type(incoming) == "table" then
		local copy: { [string]: number } = {}
		for k, v in incoming :: { [string]: any } do
			if type(k) == "string" and k ~= "" and type(v) == "number" then
				copy[k] = math.max(0, math.floor(v))
			end
		end
		baseScratch.summonHpCurrentByDefId = copy
	end
	if battleScratchFromProfile.summonLoadoutExplicitlyEmpty == true then
		baseScratch.summonLoadoutExplicitlyEmpty = true
	end
end

--- Legacy saves: all summons KO exited with trimmed belt — keep empty roster behavior until UI adds summons.
function PlayerBattleParticipantState.shouldSkipSummonTemplateBackfill(base: any): boolean
	return type(base) == "table"
		and base.summonLoadoutExplicitlyEmpty == true
		and base.mockSuppressSummonTemplateBackfill ~= true
		and type(base.summonLoadoutIds) == "table"
		and #base.summonLoadoutIds == 0
		and type(base.summonHpCurrentByDefId) ~= "table"
end

function PlayerBattleParticipantState.notifySummonBeltEdited(battle: any)
	if type(battle) ~= "table" then
		return
	end
	battle.summonLoadoutExplicitlyEmpty = nil
	pruneSummonVitalityToLoadout(battle)
end

--- Resolve the session's **current active summon def id** (entity → def via `summonById`).
local function sessionActiveSummonDefId(session: AnySession): string?
	if type(session) ~= "table" then
		return nil
	end
	local aid = session.activeSummonEntityId
	if typeof(aid) ~= "string" or aid == "" then
		return nil
	end
	local byId = session.summonById
	if type(byId) ~= "table" then
		return nil
	end
	local row = (byId :: { [string]: any })[aid]
	if type(row) ~= "table" then
		return nil
	end
	local def = row.summonDefId
	if typeof(def) ~= "string" or def == "" then
		return nil
	end
	return def
end

--- Preserve full **`session.rosterSummonDefIds`** order; snapshot HP per def (**0** keeps them dead on belt).
--- **Single source of truth:** honors the **session's** active summon when it's still on the belt and combat‑alive,
--- so an in‑battle `F` switch persists into the overworld profile (`Battle.activeSummonId`) on session end.
function PlayerBattleParticipantState.persistSummonBeltAfterSessionEnds(battle: any, session: AnySession)
	local sums = session.summons
	if type(sums) ~= "table" or #sums == 0 then
		return
	end

	local roster = session.rosterSummonDefIds
	local ordered: { string } = {}
	local seen: { [string]: boolean } = {}
	local vitality: { [string]: number } = {}

	if type(roster) == "table" then
		for _, defIdAny in roster do
			local defId = defIdAny
			if typeof(defId) ~= "string" or defId == "" or not SummonDefs.get(defId) or seen[defId] then
				continue
			end
			seen[defId] = true
			table.insert(ordered, defId)
			local hpMax = summonDefMaxHpFloor(defId)
			local hpOut = hpMax
			for _, rowAny in sums :: { any } do
				local row = rowAny
				if type(row) == "table" and row.summonDefId == defId then
					local h = row.hpCurrent
					if type(h) == "number" then
						hpOut = math.clamp(math.floor(h), 0, hpMax)
					end
					break
				end
			end
			vitality[defId] = hpOut
		end
	end

	if #ordered == 0 then
		return
	end

	local plr: Player? = if type(session) == "table" then session.player else nil
	local pname = if plr then plr.Name else "?"
	local puid = if plr then plr.UserId else 0

	battle.summonLoadoutIds = ordered
	battle.summonHpCurrentByDefId = vitality
	battle.summonLoadoutExplicitlyEmpty = nil

	local desiredActive = sessionActiveSummonDefId(session)
	local kept = false
	if desiredActive then
		for _, defId in ordered do
			if defId == desiredActive and PlayerBattleParticipantState.summonDefCombatAlive(battle, desiredActive) then
				battle.activeSummonId = desiredActive
				kept = true
				break
			end
		end
	end
	if not kept then
		PlayerBattleParticipantState.pickCompanionActiveSummonDef(battle)
	end

	Log:info("sessionEndPersistSummonVitality", "Persisted summon belt + vitality after session", {
		playerName = pname,
		playerId = puid,
		rosterCount = #ordered,
		sessionActiveDefId = desiredActive,
		activeCompanionDefId = battle.activeSummonId,
		preservedSessionActive = kept,
	})
end

--[[-------------------------------------------------------------------------
  Casting / CC (stun) — **`BattleSession`** optional field **`_playerSkillSpellLockUntilServerTime`**
---------------------------------------------------------------------------]]

local function skillSpellLockUntilTs(session: AnySession): number?
	local ts = session._playerSkillSpellLockUntilServerTime
	if typeof(ts) ~= "number" then
		return nil
	end
	return ts :: number
end

--- Non-nil **`reason`** means skill cards + spells are blocked (**`reason`** echoed to client as reject string).
function PlayerBattleParticipantState.skillOrSpellBlockedReason(session: AnySession): string?
	local ts = skillSpellLockUntilTs(session)
	if not ts then
		return nil
	end
	local now = Workspace:GetServerTimeNow()
	if now < ts then
		return "skill_spell_locked"
	end
	return nil
end

--- If a lock already runs longer, keeps it; otherwise sets end time (**`untilServerTime`** uses workspace server time clock).
function PlayerBattleParticipantState.armSkillSpellLockUntil(session: AnySession, untilServerTime: number)
	local prev = skillSpellLockUntilTs(session)
	session._playerSkillSpellLockUntilServerTime = if prev and prev > untilServerTime then prev else untilServerTime
end

function PlayerBattleParticipantState.armSkillSpellLockForSeconds(session: AnySession, durationSec: number)
	local dur = math.max(0, durationSec)
	PlayerBattleParticipantState.armSkillSpellLockUntil(session, Workspace:GetServerTimeNow() + dur)
end

function PlayerBattleParticipantState.clearSkillSpellLock(session: AnySession)
	session._playerSkillSpellLockUntilServerTime = nil
end

return PlayerBattleParticipantState
