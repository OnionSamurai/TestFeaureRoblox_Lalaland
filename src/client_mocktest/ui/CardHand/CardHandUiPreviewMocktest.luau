--[[
	Isolated `HandApp` + `HandSessionPreviewStore` for Studio UI iteration (mocktest only).
	ScreenGui **CardHandPreview** stacks above production **CardHand** (world party HUD).

	**L** toggles preview on/off (`Mocktest_CardHandUiPreview`). (I avoided — often eaten by overlay/chat.)

	Teardown on real battle only (`BattleStateUpdated` with `battleSessionId`) — not when prod CardHand mounts.

	Debug: Client Output filter `[DEBUG][CardHandUiPreview]` (central `DebugLog`, scope `CardHandUiPreview`).
]]

--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))
local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))

local Log = DebugLog.scope("CardHandUiPreview")

local HandSessionPreviewStore = require(script.Parent:WaitForChild("HandSessionPreviewStore"))

local PREVIEW_SCREEN_GUI_NAME = "CardHandPreview"
local PROD_SCREEN_GUI_NAME = "CardHand"
local TOGGLE_KEY = Enum.KeyCode.L
local POLICY_ATTR = "Mocktest_CardHandUiPreview"

local activeJanitor: any = nil
local teardownJanitor: any = nil
local inputJanitor: any = nil
local isMounted = false

type HandModules = {
	HandApp: any,
	SessionStoreContext: any,
}

local handModules: HandModules? = nil

local function policySnapshot(): { [string]: any }
	return {
		mocktestEnabled = MocktestPolicy.enabled(),
		featureEnabled = MocktestPolicy.featureEnabled(MocktestPolicy.Features.CardHandUiPreview),
		workspaceAttr = Workspace:GetAttribute(POLICY_ATTR),
		isStudio = MocktestPolicy.isStudio(),
	}
end

local function playerGuiSnapshot(): { [string]: any }
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return { playerGui = false }
	end
	local names: { string } = {}
	for _, child in playerGui:GetChildren() do
		if child:IsA("ScreenGui") then
			table.insert(names, child.Name)
		end
	end
	return {
		playerGui = true,
		screenGuis = names,
		hasPreview = playerGui:FindFirstChild(PREVIEW_SCREEN_GUI_NAME) ~= nil,
		hasProdCardHand = playerGui:FindFirstChild(PROD_SCREEN_GUI_NAME) ~= nil,
	}
end

local function getHandModules(): HandModules
	if handModules then
		return handModules
	end
	Log:debug("resolveHandModules", "Resolving Client.ui.CardHand modules", nil)
	local playerScripts = Players.LocalPlayer:WaitForChild("PlayerScripts")
	local clientRoot = playerScripts:WaitForChild("Client")
	local cardHandFolder = clientRoot:WaitForChild("ui"):WaitForChild("CardHand")
	local okHandApp, handAppOrErr = pcall(function()
		return require(cardHandFolder:WaitForChild("HandApp"))
	end)
	local okCtx, ctxOrErr = pcall(function()
		return require(cardHandFolder:WaitForChild("SessionStoreContext"))
	end)
	if not okHandApp or not okCtx then
		Log:warn("resolveHandModulesFailed", "Failed to require HandApp or SessionStoreContext", {
			handAppError = if not okHandApp then tostring(handAppOrErr) else nil,
			contextError = if not okCtx then tostring(ctxOrErr) else nil,
			cardHandPath = cardHandFolder:GetFullName(),
		})
		error("CardHandUiPreviewMocktest: HandApp module load failed")
	end
	handModules = {
		HandApp = handAppOrErr,
		SessionStoreContext = ctxOrErr,
	}
	Log:debug("resolveHandModulesOk", "HandApp modules loaded", { cardHandPath = cardHandFolder:GetFullName() })
	return handModules
end

local function stop(reason: string?)
	isMounted = false
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		local gui = playerGui:FindFirstChild(PREVIEW_SCREEN_GUI_NAME)
		if gui and gui:IsA("ScreenGui") then
			gui:Destroy()
		end
	end
	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end
	HandSessionPreviewStore.resetBattle()
	Log:info("previewStopped", "CardHand preview unmounted", {
		reason = reason or "unspecified",
		guiSnapshot = playerGuiSnapshot(),
	})
end

local function start(): string
	if isMounted then
		Log:debug("startSkipped", "Already mounted", { guiSnapshot = playerGuiSnapshot() })
		return "already_mounted"
	end
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	if playerGui:FindFirstChild(PREVIEW_SCREEN_GUI_NAME) then
		Log:warn("startSkipped", "CardHandPreview ScreenGui already in PlayerGui", playerGuiSnapshot())
		return "preview_gui_exists"
	end

	stop("restart")

	local mods: HandModules
	local okMods, modsOrErr = pcall(getHandModules)
	if not okMods then
		Log:warn("startFailed", "getHandModules threw", { error = tostring(modsOrErr) })
		return "hand_modules_error"
	end
	mods = modsOrErr

	HandSessionPreviewStore.resetBattle()
	HandSessionPreviewStore.applyFullBattleView(HandSessionPreviewStore.defaultPreviewBattleView())

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = PREVIEW_SCREEN_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = true
	screenGui.ClipToDeviceSafeArea = false
	pcall(function()
		(screenGui :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	screenGui.DisplayOrder = 50
	screenGui.Parent = playerGui

	local root = ReactRoblox.createRoot(screenGui)
	local ok, err = pcall(function()
		root:render(React.createElement(mods.SessionStoreContext.Provider :: any, {
			value = HandSessionPreviewStore :: any,
		}, React.createElement(mods.HandApp)))
	end)
	if not ok then
		screenGui:Destroy()
		Log:warn("renderFailed", "HandApp render threw", {
			error = tostring(err),
			guiSnapshot = playerGuiSnapshot(),
		})
		return "render_error"
	end

	local janitor = Janitor.new()
	activeJanitor = janitor
	isMounted = true
	janitor:Add(function()
		isMounted = false
		root:unmount()
	end)
	janitor:LinkToInstance(screenGui)

	Log:info("previewStarted", "CardHand preview mounted", {
		displayOrder = screenGui.DisplayOrder,
		guiSnapshot = playerGuiSnapshot(),
	})
	return "ok"
end

local function onRealBattleStarted(sessionId: string)
	if not isMounted then
		return
	end
	Log:info("battleTeardown", "Stopping preview because live battle snapshot arrived", {
		battleSessionId = sessionId,
		guiSnapshot = playerGuiSnapshot(),
	})
	stop("battle_session_started")
end

local function togglePreview()
	Log:debug("toggleKey", "L key toggle", {
		wasMounted = isMounted,
		guiSnapshot = playerGuiSnapshot(),
	})
	if isMounted then
		stop("toggle_off")
		return
	end
	local result = start()
	if result ~= "ok" then
		Log:warn("toggleOnFailed", "Preview did not mount after L press", {
			result = result,
			guiSnapshot = playerGuiSnapshot(),
			policy = policySnapshot(),
		})
	end
end

local function wireToggleKey()
	if inputJanitor then
		Log:debug("wireToggleKeySkipped", "Input listener already wired", nil)
		return
	end
	local janitor = Janitor.new()
	inputJanitor = janitor
	janitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean)
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if input.KeyCode ~= TOGGLE_KEY then
				return
			end
			Log:trace("keyBegan", "L key InputBegan", {
				gameProcessedEvent = gameProcessedEvent,
				isMounted = isMounted,
			})
			togglePreview()
		end),
		"Disconnect"
	)
	Log:debug("wireToggleKeyOk", "Listening for L key", { key = TOGGLE_KEY.Name })
end

local function wireBattleTeardown()
	if teardownJanitor then
		Log:debug("wireBattleTeardownSkipped", "Battle teardown already wired", nil)
		return
	end
	local janitor = Janitor.new()
	teardownJanitor = janitor

	local battleStateUpdated = ReplicatedStorage:WaitForChild("BattleStateUpdated") :: RemoteEvent
	janitor:Add(
		battleStateUpdated.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local sid = (payload :: any).battleSessionId
			if typeof(sid) == "string" and sid ~= "" then
				Log:trace("battleStateUpdated", "Live battle snapshot (may teardown preview)", {
					battleSessionId = sid,
					isMounted = isMounted,
				})
				onRealBattleStarted(sid)
			end
		end),
		"Disconnect"
	)
	Log:debug("wireBattleTeardownOk", "Listening for BattleStateUpdated battleSessionId", nil)
end

local CardHandUiPreviewMocktest = {}
local _initialized = false

function CardHandUiPreviewMocktest.init()
	if _initialized then
		Log:debug("initSkipped", "init() already ran", {
			isMounted = isMounted,
			guiSnapshot = playerGuiSnapshot(),
		})
		return
	end
	_initialized = true

	Log:info("init", "CardHand UI preview mocktest ready — press L", {
		policy = policySnapshot(),
		modulePath = script:GetFullName(),
		guiSnapshot = playerGuiSnapshot(),
	})

	wireBattleTeardown()
	wireToggleKey()
end

function CardHandUiPreviewMocktest.toggleFromMenu()
	if not _initialized then
		CardHandUiPreviewMocktest.init()
	end
	togglePreview()
end

function CardHandUiPreviewMocktest.start()
	local result = start()
	Log:debug("startApi", "start() called from API", { result = result })
end

function CardHandUiPreviewMocktest.stop()
	stop("api_stop")
end

function CardHandUiPreviewMocktest.isMounted(): boolean
	return isMounted
end

return CardHandUiPreviewMocktest
