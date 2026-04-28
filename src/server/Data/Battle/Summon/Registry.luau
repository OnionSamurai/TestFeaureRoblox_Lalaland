--[[
	Aggregates summon modules under Data/Summon/.
]]

export type SummonDef = {
	id: string,
	label: string,
	defaultCycleDuration: number,
	poolCardIds: { string },
	baseSpellIds: { string }?,
	--- Battle summon unit (optional; defaults applied in BattleSession when absent).
	combatHpMax: number?,
	innateRegenPerSec: number?,
	innateAbilityId: string?,
	--- Future: rbxassetid for InsertService / AssetService rig load.
	visualRigAssetId: number?,
	--- Optional `ReplicatedStorage.Assets.Summons.Base` model name (`SummonA` / `SummonB` / `SummonC`) for the world companion orb.
	--- When set, overrides hash mapping so in-battle switches stay visually distinct.
	worldVisualAsset: string?,
}

local parent = script.Parent

local function isValidSummonDef(def: any): boolean
	return type(def) == "table"
		and type(def.id) == "string"
		and def.id ~= ""
		and type(def.label) == "string"
		and def.label ~= ""
		and type(def.defaultCycleDuration) == "number"
		and type(def.poolCardIds) == "table"
end

local function loadSummonDefs(): { SummonDef }
	local moduleScripts: { ModuleScript } = {}
	for _, child in parent:GetChildren() do
		if child:IsA("ModuleScript") and child ~= script and string.match(child.Name, "^summon_") then
			table.insert(moduleScripts, child)
		end
	end

	table.sort(moduleScripts, function(a, b)
		return a.Name < b.Name
	end)

	local out: { SummonDef } = {}
	for _, moduleScript in moduleScripts do
		local ok, result = pcall(require, moduleScript)
		if not ok then
			warn(("[Summon.Registry] Failed to require %s: %s"):format(moduleScript.Name, tostring(result)))
			continue
		end
		if not isValidSummonDef(result) then
			warn(("[Summon.Registry] Invalid summon def in %s"):format(moduleScript.Name))
			continue
		end
		table.insert(out, result :: SummonDef)
	end
	return out
end

local defs: { SummonDef } = loadSummonDefs()
local byId: { [string]: SummonDef } = {}
for _, def in defs do
	if byId[def.id] then
		warn(("[Summon.Registry] Duplicate summon id '%s' (keeping latest)"):format(def.id))
	end
	byId[def.id] = def
end

local function get(summonId: string): SummonDef?
	return byId[summonId]
end

local function allIds(): { string }
	local ids = table.create(#defs)
	for i, def in defs do
		ids[i] = def.id
	end
	return ids
end

return {
	DEFS = defs,
	get = get,
	allIds = allIds,
}
