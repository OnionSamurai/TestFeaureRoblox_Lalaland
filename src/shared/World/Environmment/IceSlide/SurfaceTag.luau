--[[
	Process 2: Surface tag check.
	Returns whether a part has a given CollectionService tag (e.g. "Ice").
]]

local CollectionService = game:GetService("CollectionService")

local ICE_TAG = "Ice"

--[[
	Check if the given part has the specified tag.

	@param part BasePart? -- The part to check (e.g. from ground detection)
	@param tagName string? -- Tag name; defaults to "Ice"
	@return boolean -- true if part is non-nil and has the tag
]]
local function isSurfaceTagged(part: BasePart?, tagName: string?): boolean
	if part == nil then
		return false
	end
	local tag = if type(tagName) == "string" and tagName ~= "" then tagName else ICE_TAG
	return CollectionService:HasTag(part, tag)
end

return {
	isSurfaceTagged = isSurfaceTagged,
	ICE_TAG = ICE_TAG,
}
