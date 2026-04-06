--[[
	Battle-effective stats (additive v1).
]]

local function effectiveHandMax(baseHandMax: number, extraHandMax: number): number
	return baseHandMax + extraHandMax
end

return {
	effectiveHandMax = effectiveHandMax,
}
