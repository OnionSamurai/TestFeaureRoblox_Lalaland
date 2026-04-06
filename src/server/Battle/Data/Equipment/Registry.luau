--[[
	Aggregates equipment modules under Data/Equipment/.
]]

export type EquipmentDef = {
	id: string,
	label: string,
	slot: string,
	grantsModifierIds: { string },
}

local parent = script.Parent

local sources: { EquipmentDef } = {
	require(parent:WaitForChild("equip_gold_cursed_charm")) :: EquipmentDef,
	require(parent:WaitForChild("equip_xp_mentor_sigil")) :: EquipmentDef,
	require(parent:WaitForChild("equip_frost_ward_badge")) :: EquipmentDef,
}

local defs: { EquipmentDef } = sources
local byId: { [string]: EquipmentDef } = {}
for _, def in defs do
	byId[def.id] = def
end

local function get(equipmentId: string): EquipmentDef?
	return byId[equipmentId]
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
