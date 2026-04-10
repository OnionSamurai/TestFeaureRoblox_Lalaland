--[[
	Client-safe cosmetic copy for cards (non-authoritative). Server does not depend on this.
]]

export type CardFlavor = {
	flavor: string,
	rarityColor: Color3?,
}

local DEFAULT_COLOR = Color3.fromRGB(200, 200, 210)

local byId: { [string]: CardFlavor } = {
	mock_strike = { flavor = "Fast chip—burn energy to pressure.", rarityColor = DEFAULT_COLOR },
	mock_guard = { flavor = "Brace—swap tempo for safety.", rarityColor = DEFAULT_COLOR },
	mock_focus = { flavor = "Channel—set up bigger turns.", rarityColor = DEFAULT_COLOR },
	mock_spark = { flavor = "Cheap spark—filler damage.", rarityColor = DEFAULT_COLOR },
	mock_bloom = { flavor = "Grow value over the next plays.", rarityColor = DEFAULT_COLOR },
	mock_tap = { flavor = "Low-cost poke.", rarityColor = DEFAULT_COLOR },
}

local function get(cardDefId: string): CardFlavor?
	return byId[cardDefId]
end

return {
	get = get,
}
