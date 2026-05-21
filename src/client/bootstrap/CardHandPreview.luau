--[[
	Pure UI dev: isolated `HandApp` + `HandSessionPreviewStore` (no battle remotes, no `CardHand` ScreenGui).
	Toggle `ENABLE_CARD_HAND_PREVIEW_AUTOSTART` below or call `start()` / `stop()` from the command bar.

	Uses ScreenGui name **CardHandPreview** so production `CardHand` + Engage are unaffected.
	Starting real battle (`CardHand.start`) automatically calls `stop()` here if the preview module is present.
]]

--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))

local cardHandFolder = script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand")
local HandApp = require(cardHandFolder:WaitForChild("HandApp"))
local HandSessionPreviewStore = require(cardHandFolder:WaitForChild("HandSessionPreviewStore"))
local SessionStoreContext = require(cardHandFolder:WaitForChild("SessionStoreContext"))

local SCREEN_GUI_NAME = "CardHandPreview"

--- Set `true` to mount the preview hand as soon as the client loads (Studio UI iteration only).
local ENABLE_CARD_HAND_PREVIEW_AUTOSTART = false

local activeJanitor: any = nil

local function stop()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return
	end
	local gui = playerGui:FindFirstChild(SCREEN_GUI_NAME)
	if gui and gui:IsA("ScreenGui") then
		gui:Destroy()
	end
	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end
	HandSessionPreviewStore.resetBattle()
end

local function start()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	if playerGui:FindFirstChild(SCREEN_GUI_NAME) then
		return
	end

	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end

	HandSessionPreviewStore.resetBattle()
	HandSessionPreviewStore.applyFullBattleView(HandSessionPreviewStore.defaultPreviewBattleView())

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = SCREEN_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = true
	screenGui.ClipToDeviceSafeArea = false
	pcall(function()
		(screenGui :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	screenGui.DisplayOrder = 40
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	root:render(React.createElement(SessionStoreContext.Provider :: any, {
		value = HandSessionPreviewStore :: any,
	}, React.createElement(HandApp)))

	local janitor = Janitor.new()
	activeJanitor = janitor
	janitor:Add(function()
		root:unmount()
	end)
	janitor:LinkToInstance(screenGui)
end

local function autostartIfEnabled()
	if ENABLE_CARD_HAND_PREVIEW_AUTOSTART then
		task.defer(start)
	end
end

return {
	start = start,
	stop = stop,
	autostartIfEnabled = autostartIfEnabled,
	--- Read-only for tooling; change the constant in this file to toggle autostart.
	autostartEnabled = ENABLE_CARD_HAND_PREVIEW_AUTOSTART,
}
