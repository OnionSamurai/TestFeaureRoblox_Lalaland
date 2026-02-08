--[[
	Process 3: Movement mode.
	Combines ground detection and surface tag check to determine if the character is on ice.
]]

local GroundDetection = require(script.Parent.GroundDetection)
local SurfaceTag = require(script.Parent.SurfaceTag)

export type MovementModeResult = {
	onIce: boolean,
	groundPart: BasePart?,
}

--[[
	Determine whether the character is currently on an ice-tagged surface.

	@param character Model -- Character with Humanoid and HumanoidRootPart
	@param tagName string? -- Optional; defaults to "Ice"
	@return MovementModeResult -- onIce boolean and optional groundPart for debugging
]]
local function getMovementMode(character: Model, tagName: string?): MovementModeResult
	local groundPart = GroundDetection.getGroundPart(character, nil, nil)
	local onIce = SurfaceTag.isSurfaceTagged(groundPart, tagName)
	return {
		onIce = onIce,
		groundPart = groundPart,
	}
end

return {
	getMovementMode = getMovementMode,
}
