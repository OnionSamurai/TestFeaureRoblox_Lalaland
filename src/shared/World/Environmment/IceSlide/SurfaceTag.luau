--[[
	Surface tag check: does a part have the given tag?
	Uses CollectionService for "Ice" tag.
]]

local CollectionService = game:GetService("CollectionService")

local function hasTag(part: Instance, tag: string): boolean
	return CollectionService:HasTag(part, tag)
end

return {
	hasTag = hasTag,
}
