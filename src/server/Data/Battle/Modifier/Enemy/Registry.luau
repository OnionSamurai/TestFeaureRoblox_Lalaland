--[[
	Enemy encounter stat modifiers (HP, resists, etc.).
	Shield absorption uses `kind = "shield"` in Buff/ (not evaluated into HP).
]]

local parent = script.Parent

local sources = {
	require(parent:WaitForChild("enemy_hp_x2")),
	require(parent:WaitForChild("enemy_cold_resist_add_30")),
}

return {
	DEFS = sources,
}
