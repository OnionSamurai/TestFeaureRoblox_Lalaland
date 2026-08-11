--!strict
--[[
	Mounts Live Admin panel (] key).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local liveAdmin = script.Parent.Parent:WaitForChild("ui"):WaitForChild("LiveAdmin")
local LiveAdminApp = require(liveAdmin:WaitForChild("LiveAdminApp"))
local Store = require(liveAdmin:WaitForChild("LiveAdminStore"))
local UiConfig = require(liveAdmin:WaitForChild("LiveAdminUiConfig"))

local LiveAdminBoot = {}
local janitor: any = nil
local root: any = nil
local screenGui: ScreenGui? = nil

local function ensureGui(player: Player): ScreenGui
	if screenGui then
		return screenGui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LiveAdmin"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 850
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui
	root = ReactRoblox.createRoot(gui)
	return gui
end

local function render(player: Player)
	local gui = ensureGui(player)
	root:render(React.createElement(LiveAdminApp, {
		onClose = function()
			Store.setVisible(false)
			gui.Enabled = false
		end,
	}))
end

local function toggle(player: Player)
	local gui = ensureGui(player)
	if Store.getVisible() then
		Store.setVisible(false)
		gui.Enabled = false
	else
		Store.setVisible(true)
		gui.Enabled = true
		render(player)
	end
end

function LiveAdminBoot.start()
	if janitor then
		return
	end
	janitor = Janitor.new()
	local player = Players.LocalPlayer

	janitor:Add(UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == UiConfig.hotkey then
			toggle(player)
		end
	end), "Disconnect")
end

return LiveAdminBoot
