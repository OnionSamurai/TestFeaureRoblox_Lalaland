--!strict
--[[
	Central **equip / active companion** resolution for profile **`Battle.*`** (def id + vitality),
	and thin wrapper for **in-battle `trySwitchSummon`** so switches route through one module.

	Session combat rules stay inside **`BattleSession`**; this service only exposes the call + profile policy.

	**Single source of truth for active summon:** after every successful in-battle switch (manual F **and**
	KO auto-promote via **`SummonDeathService`**), this module mirrors **`session`** active def →
	**`profile.Data.Battle.activeSummonId`** and pushes **`SummonRosterSync`** so belt/roster UI + companion
	orb stay aligned with the session for the entire fight.
]]

local ServerRoot = script.Parent.Parent.Parent
local BattleFolder = script.Parent.Parent

local ParticipantState = require(BattleFolder:WaitForChild("PlayerBattleParticipantState"))
local CatalogIndex =
	require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local SummonEquipService = {}

export type BattlePlayResult = { ok: boolean, reason: string? }

--- Read the session's current active summon **def id** (entity → def via `summonById`).
local function sessionActiveSummonDefId(session: any): string?
	if type(session) ~= "table" then
		return nil
	end
	local activeEntityId = session.activeSummonEntityId
	if typeof(activeEntityId) ~= "string" or activeEntityId == "" then
		return nil
	end
	local byId = session.summonById
	if type(byId) ~= "table" then
		return nil
	end
	local row = (byId :: { [string]: any })[activeEntityId]
	if type(row) ~= "table" then
		return nil
	end
	local defId = row.summonDefId
	if typeof(defId) ~= "string" or defId == "" then
		return nil
	end
	return defId
end

--- Mirror session active → profile (`Battle.activeSummonId`) and push roster sync so overworld UI / orb track
--- the in‑battle pick the moment any switch resolves (manual F **or** KO auto-promote).
--- Lazy requires avoid load cycle: `ProfileService → SummonRosterSync` already imports this folder’s siblings.
local function mirrorSessionActiveToProfile(session: any)
	local plr = if type(session) == "table" then session.player else nil
	if typeof(plr) ~= "Instance" or not (plr :: any):IsA("Player") then
		return
	end
	local defId = sessionActiveSummonDefId(session)
	if not defId then
		return
	end

	local ProfileServiceBootstrap = require(
		ServerRoot:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService")
	)
	local profile = ProfileServiceBootstrap.Profiles[plr]
	if not profile or type(profile.Data) ~= "table" then
		return
	end
	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		battle = {}
		profile.Data.Battle = battle
	end
	if battle.activeSummonId == defId then
		return
	end
	battle.activeSummonId = defId

	local SummonRosterSync = require(
		ServerRoot:WaitForChild("bootstrap"):WaitForChild("Summon"):WaitForChild("SummonRosterSync")
	)
	SummonRosterSync.push(plr, profile)
end

--- In-battle switch to **`targetSummonEntityId`** (`F` / bench). Delegates to **`BattleSession:trySwitchSummon`**.
--- When **`suppressSwitchHandRedraw`** (KO promote): strip old owner's hand cards **without** drawing replacements.
--- On success, mirrors active def → profile (`Battle.activeSummonId`) so belt/roster + orb stay in sync mid-battle.
function SummonEquipService.trySwitchActiveEntity(
	session: any,
	targetSummonEntityId: string,
	freeEnergy: boolean?,
	suppressSwitchHandRedraw: boolean?
): BattlePlayResult
	local result = session:trySwitchSummon(targetSummonEntityId, freeEnergy, suppressSwitchHandRedraw)
	if result and result.ok then
		mirrorSessionActiveToProfile(session)
	end
	return result
end

--- After **`summonHpCurrentByDefId`** changes: keep **`activeSummonId`** if still on-belt and combat-alive, else first alive belt slot.
function SummonEquipService.equipCompanionAfterVitalityRefresh(battle: any)
	if type(battle) ~= "table" then
		return
	end
	local loadout = battle.summonLoadoutIds
	if type(loadout) ~= "table" or #loadout == 0 then
		battle.activeSummonId = ""
		return
	end
	local preferred = battle.activeSummonId
	if type(preferred) == "string" and preferred ~= "" and SummonDefs.get(preferred) then
		for _, idAny in loadout do
			if type(idAny) == "string" and idAny == preferred then
				if ParticipantState.summonDefCombatAlive(battle, preferred) then
					battle.activeSummonId = preferred
					return
				end
				break
			end
		end
	end
	ParticipantState.pickCompanionActiveSummonDef(battle)
end

return SummonEquipService
