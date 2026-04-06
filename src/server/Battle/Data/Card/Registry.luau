--[[
	Aggregates mock / card modules under Data/Card/.
	Add new cards as sibling ModuleScripts and list them in `sources`.
]]

export type CardDef = {
	id: string,
	cost: number,
	label: string,
	type: string?,
}

local parent = script.Parent

local sources: { CardDef } = {
	require(parent:WaitForChild("mock_strike")) :: CardDef,
	require(parent:WaitForChild("mock_guard")) :: CardDef,
	require(parent:WaitForChild("mock_focus")) :: CardDef,
	require(parent:WaitForChild("mock_spark")) :: CardDef,
	require(parent:WaitForChild("mock_bloom")) :: CardDef,
	require(parent:WaitForChild("mock_tap")) :: CardDef,
}

local defs: { CardDef } = sources
local byId: { [string]: CardDef } = {}
for _, def in defs do
	byId[def.id] = def
end

local function get(cardId: string): CardDef?
	return byId[cardId]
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
