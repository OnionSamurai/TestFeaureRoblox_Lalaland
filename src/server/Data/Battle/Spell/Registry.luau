--[[
	Aggregates spell modules under Data/Spell/.
]]

export type SpellDef = {
	id: string,
	label: string,
	cooldownSec: number,
	targeting: string,
	effectKind: string,
	potency: number,
}

local parent = script.Parent

local sources: { SpellDef } = {
	require(parent:WaitForChild("spell_claw_strike")) :: SpellDef,
	require(parent:WaitForChild("spell_frost_bite")) :: SpellDef,
	require(parent:WaitForChild("spell_ward_chant")) :: SpellDef,
}

local defs: { SpellDef } = sources
local byId: { [string]: SpellDef } = {}
for _, def in defs do
	byId[def.id] = def
end

local function get(spellId: string): SpellDef?
	return byId[spellId]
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
