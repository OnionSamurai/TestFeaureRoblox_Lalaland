--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local vfxRoot = Shared:WaitForChild("vfx")
local vfxController = vfxRoot:WaitForChild("VFXcontroller")
local VfxManager = require(vfxController:WaitForChild("VfxManager"))
local TaggedTrailSpiralOrchestrator = require(vfxController:WaitForChild("TaggedTrailSpiralOrchestrator"))

local VFX_ID = "TaggedTrailSpiralOrchestrator"

VfxManager.register(VFX_ID, function(payload: any?)
	TaggedTrailSpiralOrchestrator.play(payload)
end)
