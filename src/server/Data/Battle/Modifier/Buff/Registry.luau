--[[
	Buff-style modifiers (shields, future buffs).
]]

local parent = script.Parent

local sources = {
	require(parent:WaitForChild("buff_monster_shield_50")),
}

return {
	DEFS = sources,
}
