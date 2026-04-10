--[[
	Shared Item registry (IDs + categories) for inventory UI and drop tables.
	No game services.
]]

export type ItemCategory = "utility" | "craft"

export type ItemDef = {
	id: string,
	label: string,
	category: ItemCategory,
	description: string?,
	stackMax: number?,
	iconImage: string?,
}

local defs: { ItemDef } = {
	{
		id = "util_monster_skill_speed",
		label = "Monster Skill: Speed",
		category = "utility",
		description = "A utility token that will later grant speed-related effects.",
		stackMax = 99,
	},
	{
		id = "util_monster_skill_power",
		label = "Monster Skill: Power",
		category = "utility",
		description = "A utility token that will later boost damage-related effects.",
		stackMax = 99,
	},
	{
		id = "mat_wolf_fang",
		label = "Wolf Fang",
		category = "craft",
		description = "Craft material: sharpened fang from a forest wolf.",
		stackMax = 999,
	},
	{
		id = "mat_rough_hide",
		label = "Rough Hide",
		category = "craft",
		description = "Craft material: worn leather hide.",
		stackMax = 999,
	},
	{
		id = "mat_frost_shard",
		label = "Frost Shard",
		category = "craft",
		description = "Craft material: cold shard infused with ice.",
		stackMax = 999,
	},
	{
		id = "mat_glacier_core",
		label = "Glacier Core",
		category = "craft",
		description = "Rare craft core. Valuable for advanced recipes.",
		stackMax = 99,
	},
}

local byId: { [string]: ItemDef } = {}
for _, def in defs do
	byId[def.id] = def
end

local function get(id: string): ItemDef?
	return byId[id]
end

local function all(): { ItemDef }
	return defs
end

return {
	DEFS = defs,
	get = get,
	all = all,
}

