--[[
	Run TestEZ specs in Roblox Studio.
	Only runs when RunService:IsStudio().

	Switch gears:
	- Config.Enabled = false -> skip (set to true to enable)
	- Filter attribute empty or unset -> run all tests under Shared
	- Filter attribute = "MonsterLootRoll" (etc.) -> run only tests matching that name
]]

local Config = require(script.Parent:WaitForChild("Config"))

if not Config.Enabled or not game:GetService("RunService"):IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestEZ = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("testez"))
local Shared = ReplicatedStorage:WaitForChild("Shared")

local filter = script:GetAttribute("Filter")
local testNamePattern = (type(filter) == "string" and filter ~= "") and filter or nil

TestEZ.TestBootstrap:run({ Shared }, TestEZ.Reporters.TextReporter, {
	testNamePattern = testNamePattern,
})
