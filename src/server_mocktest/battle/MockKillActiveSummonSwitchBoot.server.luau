--[[
	Self-boot for active-summon KO mocktest (dev Rojo only).
	Must be named *Boot* — not `MockKillActiveSummonSwitchMocktest` (that name is the ModuleScript).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.ActiveSummonKillSwitch) then
	return
end

ServerScriptService:WaitForChild("Server")

local folder = script.Parent
local mod = folder:FindFirstChild("MockKillActiveSummonSwitchMocktest")
if not mod or not mod:IsA("ModuleScript") then
	warn("[MockKillActiveSummonSwitchBoot] ModuleScript not found under", folder:GetFullName())
	return
end

local MockKillActiveSummonSwitchMocktest = require(mod)

task.defer(function()
	MockKillActiveSummonSwitchMocktest.start()
end)
