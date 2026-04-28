--[[
	Merge ProfileService Data.Battle into a battle-ready PlayerBattleSheet for the session.
]]

local PlayerProfileSheet = require(script.Parent:WaitForChild("PlayerProfileSheet"))
local CatalogIndex = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local MonsterDefs = CatalogIndex.MonsterDefs
local SummonDefs = CatalogIndex.SummonDefs
local ProfileBootstrap = require(script.Parent.Parent:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService"))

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

	if #nextLoadout > 0 then
		base.summonLoadoutIds = nextLoadout
		base.activeSummonId = nextLoadout[1]
	end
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
	if B.activeSummonId then
		base.activeSummonId = B.activeSummonId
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
	if B.rewardModifierInstances then
		base.rewardModifierInstances = B.rewardModifierInstances
	end
	normalizeSummonLoadout(base)
	local sheet = base :: PlayerProfileSheet.PlayerBattleSheet
	applyEncounterOverride(sheet, encounterMonsterIdOverride)
	return sheet
end

return {
	resolveBattleSheet = resolveBattleSheet,
}
