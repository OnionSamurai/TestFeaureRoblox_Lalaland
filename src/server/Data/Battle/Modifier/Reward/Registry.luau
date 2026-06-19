--[[
	Reward-scope modifiers (exp, gold multipliers, etc.).
]]

local parent = script.Parent

local sources = {
	require(parent:WaitForChild("boost_exp_x2")),
	require(parent:WaitForChild("boost_gold_half")),
	require(parent:WaitForChild("boost_gold_x1_2")),
}

return {
	DEFS = sources,
}
