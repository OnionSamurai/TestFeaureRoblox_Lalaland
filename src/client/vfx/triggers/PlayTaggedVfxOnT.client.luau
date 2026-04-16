--!strict

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(
	Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager")
)

local PARTICLE_VFX_ID = "TaggedVfxOrchestrator"
local TRAIL_VFX_ID = "TaggedTrailSpiralOrchestrator"
local TAG_NAME = "VFXset"
local PARTICLE_SOURCE_PATH = "VFXasset/VFXset/Skills/Heal"
local TRAIL_SOURCE_PATH = "VFXasset/VFXset/Skills/Heal"
local MIN_TRIGGER_INTERVAL = 0.08

local janitor = Janitor.new()
local lastTriggerAt = 0

local function getLocalHumanoidRootCFrame(): CFrame?
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return nil
	end
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.CFrame
	end
	return nil
end

janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode ~= Enum.KeyCode.T then
		return
	end
	local now = os.clock()
	if now - lastTriggerAt < MIN_TRIGGER_INTERVAL then
		return
	end
	lastTriggerAt = now
	local spawnCFrame = getLocalHumanoidRootCFrame()

	local particlePayload = {
		tagName = TAG_NAME,
		sourcePath = PARTICLE_SOURCE_PATH,
		spawnCFrame = spawnCFrame,
	}
	VfxManager.play(PARTICLE_VFX_ID, particlePayload)
	VfxManager.play(TRAIL_VFX_ID, {
		tagName = TAG_NAME,
		sourcePath = TRAIL_SOURCE_PATH,
		spawnCFrame = spawnCFrame,
	})
end), "Disconnect")

janitor:LinkToInstance(script)
