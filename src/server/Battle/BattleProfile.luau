--[[
	Merge ProfileService Data.Battle into a battle-ready PlayerBattleSheet for the session.
]]

local PlayerProfileSheet = require(script.Parent:WaitForChild("PlayerProfileSheet"))
local CatalogIndex = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local MonsterDefs = CatalogIndex.MonsterDefs
local SummonDefs = CatalogIndex.SummonDefs
local ProfileBootstrap = require(script.Parent.Parent:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService"))
local ParticipantState = require(script.Parent:WaitForChild("PlayerBattleParticipantState"))

local function shallowCopy(t: { [string]: any }): { [string]: any }
	local out: { [string]: any } = {}
	for k, v in t do
		out[k] = v
	end
	return out
end

local function applyEncounterOverride(sheet: PlayerProfileSheet.PlayerBattleSheet, encounterMonsterIdOverride: string?)
	if not encounterMonsterIdOverride or encounterMonsterIdOverride == "" then
		return
	end
	if MonsterDefs.get(encounterMonsterIdOverride) then
		(sheet :: any).encounterMonsterId = encounterMonsterIdOverride
	else
		warn(
			('[BattleProfile] Unknown encounterMonsterId override "%s"; keeping profile/default'):format(encounterMonsterIdOverride)
		)
	end
end

local function normalizeSummonLoadout(base: any)
	if ParticipantState.shouldSkipSummonTemplateBackfill(base) then
		base.summonLoadoutIds = {}
		base.activeSummonId = ""
		return
	end

	local nextLoadout: { string } = {}
	local seen: { [string]: boolean } = {}
	local function pushSummonId(id: any)
		if type(id) ~= "string" or id == "" then
			return
		end
		if seen[id] then
			return
		end
		if not SummonDefs.get(id) then
			return
		end
		seen[id] = true
		table.insert(nextLoadout, id)
	end

	local active = base.activeSummonId
	pushSummonId(active)

	if type(base.summonLoadoutIds) == "table" then
		for _, id in base.summonLoadoutIds do
			pushSummonId(id)
			if #nextLoadout >= 3 then
				break
			end
		end
	end

	--- Set by **`MockProfile` scenario `zero_summons`** on saved **`Battle`** — skips starter/catalog fill so empty roster stays empty.
	if base.mockSuppressSummonTemplateBackfill ~= true then
		local defaultLoadout = PlayerProfileSheet.DEFAULT.summonLoadoutIds
		if type(defaultLoadout) == "table" and #nextLoadout < 3 then
			for _, id in defaultLoadout do
				pushSummonId(id)
				if #nextLoadout >= 3 then
					break
				end
			end
		end

		if #nextLoadout < 3 then
			for _, id in SummonDefs.allIds() do
				pushSummonId(id)
				if #nextLoadout >= 3 then
					break
				end
			end
		end
	end

	if #nextLoadout > 0 then
		base.summonLoadoutIds = nextLoadout
		ParticipantState.pickCompanionActiveSummonDef(base)
	else
		base.summonLoadoutIds = {}
		base.activeSummonId = ""
	end
end

--- Same ordering as `BattleSession` roster build; used to gate battle start when roster is empty.
local function previewSummonRosterDefIds(mockSheet: PlayerProfileSheet.PlayerBattleSheet): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local source = mockSheet.summonLoadoutIds
	if source then
		for _, summonDefId in source do
			if type(summonDefId) == "string" and summonDefId ~= "" and not seen[summonDefId] then
				seen[summonDefId] = true
				table.insert(out, summonDefId)
				if #out >= 3 then
					break
				end
			end
		end
	end
	local active = mockSheet.activeSummonId
	if #out == 0 and type(active) == "string" and active ~= "" then
		table.insert(out, active)
	elseif type(active) == "string" and active ~= "" then
		local found = false
		for _, id in out do
			if id == active then
				found = true
				break
			end
		end
		if not found and #out < 3 then
			table.insert(out, 1, active)
			if #out > 3 then
				table.remove(out)
			end
		end
	end
	--- Filter unknown defs (stale profile rows).
	local valid: { string } = {}
	local seen2: { [string]: boolean } = {}
	for _, id in out do
		if SummonDefs.get(id) and not seen2[id] then
			seen2[id] = true
			table.insert(valid, id)
		end
	end
	return valid
end

--- When `encounterMonsterIdOverride` is a valid catalog id, it replaces profile/default encounter (world start).
local function resolveBattleSheet(player: Player, encounterMonsterIdOverride: string?): PlayerProfileSheet.PlayerBattleSheet
	local base = shallowCopy(PlayerProfileSheet.DEFAULT :: any) :: any
	local profile = ProfileBootstrap.Profiles[player]
	if not profile then
		local sheet = base :: PlayerProfileSheet.PlayerBattleSheet
		applyEncounterOverride(sheet, encounterMonsterIdOverride)
		return sheet
	end
	local B = profile.Data.Battle
	if not B then
		local sheet = base :: PlayerProfileSheet.PlayerBattleSheet
		applyEncounterOverride(sheet, encounterMonsterIdOverride)
		return sheet
	end
	if B.equippedEquipmentIds then
		base.equippedEquipmentIds = B.equippedEquipmentIds
	end
	if typeof(B.activeSummonId) == "string" then
		base.activeSummonId = B.activeSummonId
	end
	if B.ownedSummonIds ~= nil then
		base.ownedSummonIds = B.ownedSummonIds
	end
	if B.summonLoadoutIds ~= nil then
		base.summonLoadoutIds = B.summonLoadoutIds
	end
	if B.characterPoolCardIds ~= nil then
		base.characterPoolCardIds = B.characterPoolCardIds
	end
	if B.ownedCardIds ~= nil then
		base.ownedCardIds = B.ownedCardIds
	end
	if B.encounterMonsterId then
		base.encounterMonsterId = B.encounterMonsterId
	end
	if typeof(B.playerBattleHpMax) == "number" and B.playerBattleHpMax > 0 then
		base.playerBattleHpMax = B.playerBattleHpMax
	end
	if typeof(B.playerBattleHpCurrent) == "number" and B.playerBattleHpCurrent >= 0 then
		base.playerBattleHpCurrent = B.playerBattleHpCurrent
	end
	if type(B.devBypassOwnership) == "boolean" then
		base.devBypassOwnership = B.devBypassOwnership
	end
	if type(B.mockSuppressSummonTemplateBackfill) == "boolean" then
		base.mockSuppressSummonTemplateBackfill = B.mockSuppressSummonTemplateBackfill
	end
	if B.rewardModifierInstances then
		base.rewardModifierInstances = B.rewardModifierInstances
	end
	ParticipantState.mergeSavedSummonVitality(B, base)
	normalizeSummonLoadout(base)
	local sheet = base :: PlayerProfileSheet.PlayerBattleSheet
	applyEncounterOverride(sheet, encounterMonsterIdOverride)
	return sheet
end

local function resolveProfileActiveSummonDefId(player: Player): string?
	local profile = ProfileBootstrap.Profiles[player]
	if not profile then
		return nil
	end
	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		return nil
	end
	local active = battle.activeSummonId
	if
		type(active) == "string"
		and active ~= ""
		and SummonDefs.get(active)
		and ParticipantState.summonDefCombatAlive(battle, active)
	then
		return active
	end
	local loadout = battle.summonLoadoutIds
	if type(loadout) == "table" then
		for _, id in loadout do
			if
				type(id) == "string"
				and id ~= ""
				and SummonDefs.get(id)
				and ParticipantState.summonDefCombatAlive(battle, id)
			then
				return id
			end
		end
	end
	return nil
end

return {
	resolveBattleSheet = resolveBattleSheet,
	resolveProfileActiveSummonDefId = resolveProfileActiveSummonDefId,
	previewSummonRosterDefIds = previewSummonRosterDefIds,
}
