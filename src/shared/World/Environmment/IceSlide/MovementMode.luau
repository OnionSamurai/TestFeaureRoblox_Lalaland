--[[
	Movement mode: combines ground detection and surface tag to determine if character is on ice.
]]

local GroundDetection = require(script.Parent.GroundDetection)
local SurfaceTag = require(script.Parent.SurfaceTag)

local function getMovementMode(character: Model, surfaceTag: string): { onIce: boolean }
	local groundPart = GroundDetection.getGroundPart(character)
	if not groundPart then
		return { onIce = false }
	end
	local onIce = SurfaceTag.hasTag(groundPart, surfaceTag)
	return { onIce = onIce }
end

return {
	getMovementMode = getMovementMode,
}
