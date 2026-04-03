--[[
	Card hand: ScreenGui + React root (grid hand, hover spring, deck stack decoration).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))

local HandApp = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("HandApp"))

local function start()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CardHand"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	root:render(React.createElement(HandApp))

	local janitor = Janitor.new()
	janitor:Add(function()
		root:unmount()
	end)
	janitor:LinkToInstance(screenGui)
end

return {
	start = start,
}
