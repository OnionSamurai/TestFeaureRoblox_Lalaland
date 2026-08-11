--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local vfxRoot = Shared:WaitForChild("vfx")
local vfxController = vfxRoot:WaitForChild("VFXcontroller")
local VfxManager = require(vfxController:WaitForChild("VfxManager"))
local TaggedVfxOrchestrator = require(vfxController:WaitForChild("TaggedVfxOrchestrator"))

local VFX_ID = "TaggedVfxOrchestrator"

VfxManager.register(VFX_ID, function(payload: any?)
	TaggedVfxOrchestrator.play(payload)
end)
