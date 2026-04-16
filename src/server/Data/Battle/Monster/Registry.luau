--[[
	Aggregates monster modules under Data/Monster/.
]]

export type LootEntry = {
	itemId: string,
	weight: number,
}

--- Matches `Shared.Battle.MonsterAnimationService.MonsterSpriteSheetConfig` (UI spritesheet + named frame ranges).
export type MonsterSpriteSheetSpec = {
	imageAssetId: string | number,
	textureWidthPx: number,
	textureHeightPx: number,
	gridColumns: number,
	gridRows: number,
	ranges: { { name: string, from: number, to: number } },
}

export type MonsterDef = {
	id: string,
	label: string,
	baseHp: number,
	baseAtk: number,
	actionCooldownSec: number,
	--- Attack animation lead time before cooldown starts (per-monster).
	attackAnimationSec: number?,
	--- Per-hit crit chance [0..1] for monster auto-attacks.
	critChance: number?,
	--- Crit damage multiplier (e.g. 1.5 = +50% damage).
	critMultiplier: number?,
	spellIds: { string },
	tags: { string }?,
	--- Granted once when this enemy row is defeated (multiplied by session reward modifiers).
	killRewardGold: number?,
	killRewardExp: number?,
	--- Independent weighted rolls; use itemId "none" with weight for "no item" outcomes if desired.
	lootTable: { LootEntry }?,
	lootPickCount: number?,
	--- Optional battle/UI spritesheet; use `MonsterAnimationService` helpers with this table.
	spriteSheet: MonsterSpriteSheetSpec?,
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
