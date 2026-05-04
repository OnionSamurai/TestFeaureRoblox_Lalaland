--!strict
--[[
	Central **equip / active companion** resolution for profile **`Battle.*`** (def id + vitality),
	and thin wrapper for **in-battle `trySwitchSummon`** so switches route through one module.

	Session combat rules stay inside **`BattleSession`**; this service only exposes the call + profile policy.
]]

local ServerRoot = script.Parent.Parent.Parent
local BattleFolder = script.Parent.Parent

local ParticipantState = require(BattleFolder:WaitForChild("PlayerBattleParticipantState"))
local CatalogIndex =
	require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local SummonEquipService = {}

export type BattlePlayResult = { ok: boolean, reason: string? }

--- In-battle switch to **`targetSummonEntityId`** (`F` / bench). Delegates to **`BattleSession:trySwitchSummon`**.
--- When **`suppressSwitchHandRedraw`** (KO promote): strip old owner's hand cards **without** drawing replacements.
function SummonEquipService.trySwitchActiveEntity(
	session: any,
	targetSummonEntityId: string,
	freeEnergy: boolean?,
	suppressSwitchHandRedraw: boolean?
): BattlePlayResult
	return session:trySwitchSummon(targetSummonEntityId, freeEnergy, suppressSwitchHandRedraw)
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
