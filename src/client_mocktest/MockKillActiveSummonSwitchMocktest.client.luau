--!strict
--[[
	MOCKTEST (temporary): press **K** during battle to ask the server to KO your **active** summon and
	trigger the real auto-promote / profile-mirror path (see `MockKillActiveSummonSwitchMocktest`).

	Disable: `Workspace.Mocktest_ActiveSummonKillSwitch` = false (see `MocktestPolicy`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.ActiveSummonKillSwitch) then
	return
end

local REMOTE_NAME = "MocktestKillActiveSummonSwitch"
local TRIGGER_KEY = Enum.KeyCode.K
local TRIGGER_COOLDOWN = 0.35

local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME) :: RemoteEvent
local janitor = Janitor.new()
local lastFireAt = 0

janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean)
	if gameProcessedEvent then
		return
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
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

print("[MockKillActiveSummonSwitchMocktest] loaded — K = KO active summon + auto-promote (battle only)")
