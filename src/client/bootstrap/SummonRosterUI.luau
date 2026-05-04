--[[
	Summon roster ScreenGui: owned collection vs equipped belt + active companion.
	Button sits left of the Inventory bag; hidden during battle (same rule as bag).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local SummonRosterApp =
	require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("SummonRoster"):WaitForChild("SummonRosterApp"))
local SummonRosterStore =
	require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("SummonRoster"):WaitForChild("SummonRosterStore"))
local HandSessionStore =
	require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("HandSessionStore"))

local SCREEN_GUI_NAME = "SummonRosterUI"
local BUTTON_GUI_NAME = "SummonRosterButtonUI"

local activeJanitor: any = nil
local buttonGui: ScreenGui? = nil
local buttonConnCleanup: (() -> ())? = nil

local function unmount()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		local gui = playerGui:FindFirstChild(SCREEN_GUI_NAME)
		if gui and gui:IsA("ScreenGui") then
			gui:Destroy()
		end
	end
	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end
end

local function mount()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	if playerGui:FindFirstChild(SCREEN_GUI_NAME) then
		return
	end

	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = SCREEN_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	root:render(React.createElement(SummonRosterApp, {
		onClose = unmount,
	}))

	local janitor = Janitor.new()
	activeJanitor = janitor
	janitor:Add(function()
		root:unmount()
	end)
	janitor:Add(screenGui, "Destroy")
end

local function toggle()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui and playerGui:FindFirstChild(SCREEN_GUI_NAME) then
		unmount()
	else
		mount()
	end
end

local function isInBattle(): boolean
	local view = HandSessionStore.getBattleView()
	return typeof(view) == "table" and view.battleSessionId ~= nil
end

local function ensureButton()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local existing = playerGui:FindFirstChild(BUTTON_GUI_NAME)
	if existing and existing:IsA("ScreenGui") then
		buttonGui = existing
		return
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = BUTTON_GUI_NAME
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.IgnoreGuiInset = false
	sg.Parent = playerGui

	local btn = Instance.new("TextButton")
	btn.Name = "SummonRosterButton"
	btn.AnchorPoint = Vector2.new(1, 1)
	--- Left of Inventory "Bag" (54px + 8px gap + this 54px from right edge of viewport).
	btn.Position = UDim2.new(1, -76, 1, -14)
	btn.Size = UDim2.fromOffset(54, 54)
	btn.BackgroundColor3 = Color3.fromRGB(24, 32, 44)
	btn.BorderSizePixel = 0
	btn.Text = "Sum"
	btn.TextColor3 = Color3.fromRGB(220, 235, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.AutoButtonColor = true
	btn.Parent = sg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(110, 150, 200)
	stroke.Transparency = 0.35
	stroke.Parent = btn

	btn.Activated:Connect(function()
		if isInBattle() then
			return
		end
		toggle()
	end)

	buttonGui = sg
end

local function updateButtonVisibility()
	if not buttonGui then
		return
	end
	buttonGui.Enabled = not isInBattle()
end

local function start()
	SummonRosterStore.start()
	ensureButton()
	updateButtonVisibility()
	if buttonConnCleanup then
		buttonConnCleanup()
		buttonConnCleanup = nil
	end
	buttonConnCleanup = HandSessionStore.subscribe(function()
		updateButtonVisibility()
		if isInBattle() then
			unmount()
		end
	end)
end

return {
	start = start,
	toggle = toggle,
}
