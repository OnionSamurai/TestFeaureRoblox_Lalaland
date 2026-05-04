--!strict
--[[
	Registers TaggedVfx* handlers with **`VfxManager`** once — shared by **`BattleSkillVfxClient`** and **`SummonSwitchOrbVfx`**.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local vfxController = Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))
local TaggedVfxOrchestrator = require(vfxController:WaitForChild("TaggedVfxOrchestrator"))
local TaggedTrailSpiralOrchestrator = require(vfxController:WaitForChild("TaggedTrailSpiralOrchestrator"))

local registered = false

local VfxClientOrchestratorRegister = {}

function VfxClientOrchestratorRegister.ensure(): ()
	if registered then
		return
	end
	registered = true

	VfxManager.register("TaggedVfxOrchestrator", function(payload: any?)
		TaggedVfxOrchestrator.play(payload)
	end)

	VfxManager.register("TaggedTrailSpiralOrchestrator", function(payload: any?)
		TaggedTrailSpiralOrchestrator.play(payload)
	end)
end

return VfxClientOrchestratorRegister
