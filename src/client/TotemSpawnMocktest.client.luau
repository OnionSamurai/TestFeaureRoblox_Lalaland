--[[
	Temporary mocktest input:
	Press G to ask server to spawn totems around your player.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local REMOTE_NAME = "TotemSpawnMocktest"
local TRIGGER_KEY = Enum.KeyCode.G
local TRIGGER_COOLDOWN = 0.35

local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME) :: RemoteEvent
local janitor = Janitor.new()
local lastFireAt = 0

janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean)
	if gameProcessedEvent then
		return
	end
	if input.KeyCode ~= TRIGGER_KEY then
		return
	end
	local now = os.clock()
	if now - lastFireAt < TRIGGER_COOLDOWN then
		return
	end
	lastFireAt = now
	remote:FireServer()
end), "Disconnect")
