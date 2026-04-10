--[[
	Aggregates summon modules under Data/Summon/.
]]

export type SummonDef = {
	id: string,
	label: string,
	defaultCycleDuration: number,
	poolCardIds: { string },
	baseSpellIds: { string }?,
}

local parent = script.Parent

local sources: { SummonDef } = {
	require(parent:WaitForChild("summon_starter_fox")) :: SummonDef,
	require(parent:WaitForChild("summon_ice_sprite")) :: SummonDef,
}

local defs: { SummonDef } = sources
local byId: { [string]: SummonDef } = {}
for _, def in defs do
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
