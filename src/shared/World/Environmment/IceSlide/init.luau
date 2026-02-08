--[[
	IceSlide: process-based ice sliding when walking on parts tagged "Ice".
	Exposes submodules for use by the client controller.
]]

return {
	GroundDetection = require(script.GroundDetection),
	SurfaceTag = require(script.SurfaceTag),
	MovementMode = require(script.MovementMode),
	IceMovement = require(script.IceMovement),
}
