--[[
	Aggregates modifier modules under Data/Modifier/.
]]

export type ModifierScope = "player" | "enemyMonster" | "reward"
export type ModifierOp = "add" | "mul" | "override" | "clampMin" | "clampMax"

export type ModifierDef = {
	id: string,
	scope: ModifierScope,
	stat: string,
	op: ModifierOp,
	value: number,
}

local parent = script.Parent

local sources: { ModifierDef } = {
	require(parent:WaitForChild("boost_exp_x2")) :: ModifierDef,
	require(parent:WaitForChild("boost_gold_half")) :: ModifierDef,
	require(parent:WaitForChild("enemy_hp_x2")) :: ModifierDef,
	require(parent:WaitForChild("enemy_cold_resist_add_30")) :: ModifierDef,
}

local defs: { ModifierDef } = sources
local byId: { [string]: ModifierDef } = {}
for _, def in defs do
	byId[def.id] = def
end

local function get(modifierId: string): ModifierDef?
	return byId[modifierId]
end

return {
	DEFS = defs,
	get = get,
}
