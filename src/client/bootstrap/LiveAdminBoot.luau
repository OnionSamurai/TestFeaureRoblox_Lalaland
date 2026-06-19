--[[
	Live admin bootstrap — `]` toggles operator panel (server must authorize).
	ModuleScript (require from Main.client) — not *.client.luau (LocalScript cannot be required).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local LiveAdminApp = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("LiveAdmin"):WaitForChild("LiveAdminApp"))
local Store = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("LiveAdmin"):WaitForChild("LiveAdminStore"))

local SCREEN_GUI_NAME = "LiveAdminUI"
local REQUEST_REMOTE = "Admin_RequestPanel"
local ACTION_NAME = "LiveAdminToggle"
local TRIGGER_KEY = Enum.KeyCode.RightBracket
local COOLDOWN_SEC = 0.35

local activeJanitor: any = nil
local lastToggleAt = 0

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
	screenGui.DisplayOrder = 50
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	root:render(React.createElement(LiveAdminApp))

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
		return false, "Admin_RequestPanel missing"
	end
	local ok, payload = pcall(function()
		return remote:InvokeServer()
	end)
	if not ok then
		return false, ("Invoke failed: %s"):format(tostring(payload))
	end
	if type(payload) ~= "table" or payload.open ~= true then
		local code = if type(payload) == "table" then payload.code else nil
		if code == "NOT_AUTHORIZED" then
			return false, "Not authorized — add UserId to LiveAdminConfig.ALLOWED_USER_IDS (Studio: ALLOW_IN_STUDIO)"
		end
		return false, "Not authorized"
	end
	Store.set({
		open = true,
		players = payload.players or {},
		modifiers = payload.modifiers or {},
		durationPresets = payload.durationPresets or { "30m" },
		actions = payload.actions,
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
		warn(("[LiveAdmin] %s"):format(reason))
	end
end

local function start()
	local function onToggle()
		togglePanel()
	end

	ContextActionService:BindAction(ACTION_NAME, function(_name, state)
		if state == Enum.UserInputState.Begin then
			onToggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, TRIGGER_KEY)

	print("[LiveAdmin] ready — press ] for operator panel")
end

return {
	start = start,
}
