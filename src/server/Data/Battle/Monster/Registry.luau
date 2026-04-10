--[[
	Aggregates monster modules under Data/Monster/.
]]

export type LootEntry = {
	itemId: string,
	weight: number,
}

export type MonsterDef = {
	id: string,
	label: string,
	baseHp: number,
	baseAtk: number,
	actionCooldownSec: number,
	spellIds: { string },
	tags: { string }?,
	--- Granted once when this enemy row is defeated (multiplied by session reward modifiers).
	killRewardGold: number?,
	killRewardExp: number?,
	--- Independent weighted rolls; use itemId "none" with weight for "no item" outcomes if desired.
	lootTable: { LootEntry }?,
	lootPickCount: number?,
}

local parent = script.Parent

local sources: { MonsterDef } = {
	require(parent:WaitForChild("monster_forest_wolf")) :: MonsterDef,
	require(parent:WaitForChild("monster_glacier_hound")) :: MonsterDef,
}

local defs: { MonsterDef } = sources
local byId: { [string]: MonsterDef } = {}
for _, def in defs do
	byId[def.id] = def
end

local function get(monsterId: string): MonsterDef?
	return byId[monsterId]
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
