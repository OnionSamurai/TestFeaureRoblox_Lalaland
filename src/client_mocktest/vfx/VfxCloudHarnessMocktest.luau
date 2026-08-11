--!strict
--[[
	Cloud VFX harness (mocktest): preload status, reload bundles, play Heal orchestrator at HRP.
	G menu → VFX tab → Run opens this panel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local Actions = require(script.Parent:WaitForChild("VfxCloudHarnessActions"))
local Store = require(script.Parent:WaitForChild("VfxCloudHarnessStore"))

local ClientRoot = script.Parent.Parent.Parent:WaitForChild("Client")
local VfxBundleLoadService = require(ClientRoot:WaitForChild("vfx"):WaitForChild("VfxBundleLoadService"))

local SCREEN_GUI_NAME = "VfxCloudHarnessUI"

local activeJanitor: any = nil
local pollThread: thread? = nil
local _initialized = false

local VfxCloudHarnessMocktest = {}

local function refreshLoadState()
	Store.set({
		healLoadState = VfxBundleLoadService.getState(Actions.healSourcePath()),
	})
end

local function startPolling()
	if pollThread then
		return
	end
	pollThread = task.spawn(function()
		while Store.get().open do
			refreshLoadState()
			task.wait(0.35)
		end
		pollThread = nil
	end)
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
	refreshLoadState()

	local VfxCloudHarnessApp = require(script.Parent:WaitForChild("VfxCloudHarnessApp"))

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = SCREEN_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 48
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	root:render(React.createElement(VfxCloudHarnessApp))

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

	Store.set({ open = true })
	startPolling()
end

function VfxCloudHarnessMocktest.init()
	if _initialized then
		return
	end
	_initialized = true
	if MocktestPolicy.featureEnabled(MocktestPolicy.Features.VfxCloudHarness) then
		Actions.ensureServices()
	end
	print("[VfxCloudHarness] ready — G → VFX tab → Cloud VFX harness")
end

function VfxCloudHarnessMocktest.toggleFromMenu()
	if not MocktestPolicy.featureEnabled(MocktestPolicy.Features.VfxCloudHarness) then
		return
	end
	if not _initialized then
		VfxCloudHarnessMocktest.init()
	end
	if Store.get().open then
		unmount()
		return
	end
	mount()
end

function VfxCloudHarnessMocktest.isOpen(): boolean
	return Store.get().open
end

return VfxCloudHarnessMocktest
