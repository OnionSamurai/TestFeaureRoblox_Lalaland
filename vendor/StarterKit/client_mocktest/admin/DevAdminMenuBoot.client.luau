--!strict
--[[
	G key → Dev Admin Menu (mocktest panel). Self-boots when MocktestPolicy allows.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local DevAdminMenuApp = require(script.Parent:WaitForChild("DevAdminMenuApp"))
local Store = require(script.Parent:WaitForChild("DevAdminMenuStore"))
local UiConfig = require(script.Parent:WaitForChild("DevAdminMenuUiConfig"))

if not MocktestPolicy.enabled() then
	return
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DevAdminMenu"
screenGui.ResetOnSpawn = false
screenGui.Enabled = false
screenGui.DisplayOrder = 900
screenGui.Parent = playerGui

local root = ReactRoblox.createRoot(screenGui)
local janitor = Janitor.new()

local function render()
	root:render(React.createElement(DevAdminMenuApp, {
		onClose = function()
			Store.setVisible(false)
			screenGui.Enabled = false
		end,
	}))
end

local function open()
	screenGui.Enabled = true
	Store.setVisible(true)
	render()
end

local function toggle()
	if Store.getVisible() then
		Store.setVisible(false)
		screenGui.Enabled = false
	else
		open()
	end
end

janitor:Add(UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == UiConfig.hotkey then
		toggle()
	end
end), "Disconnect")

janitor:LinkToInstance(screenGui)

print("[DevAdminMenu] Press G to open dev mocktest panel.")
