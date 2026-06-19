--[[
	Dev mocktest menu bootstrap — G toggles panel (MocktestPolicy + server ack).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local DevAdminMenuApp = require(script.Parent:WaitForChild("DevAdminMenuApp"))
local Store = require(script.Parent:WaitForChild("DevAdminMenuStore"))

local SCREEN_GUI_NAME = "DevAdminMenuUI"
local REQUEST_REMOTE = "DevAdmin_RequestPanel"
local ACTION_NAME = "DevAdminMenuToggle"
local TRIGGER_KEY = Enum.KeyCode.G
local COOLDOWN_SEC = 0.35

local activeJanitor: any = nil
local lastToggleAt = 0

if not MocktestPolicy.enabled() then
	return
end

local function destroyGui()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		local gui = playerGui:FindFirstChild(SCREEN_GUI_NAME)
		if gui then
			gui:Destroy()
		end
	end
	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end
end

local function unmount()
	destroyGui()
	Store.set({ open = false })
end

local function mount()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	destroyGui()

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = SCREEN_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 49
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	root:render(React.createElement(DevAdminMenuApp))

	local janitor = Janitor.new()
	activeJanitor = janitor
	janitor:Add(function()
		root:unmount()
	end)
	janitor:Add(screenGui, "Destroy")
	janitor:Add(Store.subscribe(function()
		if not Store.get().open then
			unmount()
		end
	end))
end

local function requestPanel(): (boolean, string?)
	local remote = ReplicatedStorage:WaitForChild(REQUEST_REMOTE, 8)
	if not remote or not remote:IsA("RemoteFunction") then
		return false, "DevAdmin_RequestPanel missing (is server Mocktest entry running?)"
	end
	local ok, payload = pcall(function()
		return remote:InvokeServer()
	end)
	if not ok then
		return false, ("Invoke failed: %s"):format(tostring(payload))
	end
	if type(payload) ~= "table" or payload.open ~= true then
		return false, "Not authorized for dev menu"
	end
	Store.set({
		open = true,
		serverEntries = payload.serverEntries or {},
		clientEntries = payload.clientEntries or {},
		statusMessage = nil,
		statusOk = nil,
	})
	return true, nil
end

local function togglePanel()
	local now = os.clock()
	if now - lastToggleAt < COOLDOWN_SEC then
		return
	end
	lastToggleAt = now

	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui and playerGui:FindFirstChild(SCREEN_GUI_NAME) then
		unmount()
		return
	end

	local opened, reason = requestPanel()
	if opened then
		mount()
	elseif reason then
		warn(("[DevAdminMenu] %s"):format(reason))
	end
end

ContextActionService:BindAction(ACTION_NAME, function(_name, state)
	if state == Enum.UserInputState.Begin then
		togglePanel()
	end
	return Enum.ContextActionResult.Pass
end, false, TRIGGER_KEY)

print("[DevAdminMenu] ready — press G for mocktest menu")
