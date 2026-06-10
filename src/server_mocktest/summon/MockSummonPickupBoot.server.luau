--[[
	Self-boot for `mocksummon` proximity pickups (dev Rojo only).
	Must be named *Boot* — not `MockSummonPickupMocktest` (that name is the ModuleScript).

	Disable: Workspace `Mocktest_SummonMockPickup` = false.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.SummonMockPickup) then
	print("[MockSummonPickupBoot] skipped — SummonMockPickup disabled or not in dev environment")
	return
end

ServerScriptService:WaitForChild("Server")

local folder = script.Parent
local mod = folder:FindFirstChild("MockSummonPickupMocktest")
if not mod or not mod:IsA("ModuleScript") then
	warn("[MockSummonPickupBoot] ModuleScript MockSummonPickupMocktest not found under", folder:GetFullName())
	return
end

local MockSummonPickupMocktest = require(mod)

task.defer(function()
	MockSummonPickupMocktest.start()
end)
