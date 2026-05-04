--[[
	Starts mocktest-only server systems. Present only when syncing with default.project.json
	(not production.project.json). Remotes are created by Server/Main (Remotes init).

	Ally-tag summon targeting is **production**: `AllyTaggedSummonPickClient` + `SummonVisualSmoother` (`ally` tag).

	Per-feature off: `Workspace.Mocktest_BattleRadiusSpawn = false` (see `MocktestPolicy`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local BattleRadiusSpawnMocktest = require(script.Parent:WaitForChild("BattleRadiusSpawnMocktest"))
local MockSummonPickupMocktest = require(script.Parent:WaitForChild("MockSummonPickupMocktest"))

if MocktestPolicy.featureEnabled(MocktestPolicy.Features.BattleRadiusSpawn) then
	BattleRadiusSpawnMocktest.start()
end

if MocktestPolicy.featureEnabled(MocktestPolicy.Features.SummonMockPickup) then
	MockSummonPickupMocktest.start()
end
