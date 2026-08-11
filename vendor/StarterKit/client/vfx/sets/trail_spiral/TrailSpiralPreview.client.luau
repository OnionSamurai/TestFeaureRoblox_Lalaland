--!strict
-- Orchestrator entry for TrailSpiral module.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(
	Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager")
)
local TrailDirector = require(Shared:WaitForChild("vfx"):WaitForChild("components"):WaitForChild("TrailDirector"))

local PLAY_REQUEST_EVENT_NAME = "TrailVfxPlayRequest"
local VFX_ID = "TrailSpiral"

local function getOrCreatePlayRequestEvent(): BindableEvent
	local existing = ReplicatedStorage:FindFirstChild(PLAY_REQUEST_EVENT_NAME)
	if existing and existing:IsA("BindableEvent") then
		return existing
	end
	local evt = Instance.new("BindableEvent")
	evt.Name = PLAY_REQUEST_EVENT_NAME
	evt.Parent = ReplicatedStorage
	return evt
end

getOrCreatePlayRequestEvent().Event:Connect(function(model: Instance?)
	local payload = if model and model:IsA("Model") then { model = model } else nil
	TrailDirector.play(payload)
end)

VfxManager.register(VFX_ID, function(payload: any?)
	TrailDirector.play(payload)
end)

