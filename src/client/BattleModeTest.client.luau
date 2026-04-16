--[[
	Client battle-mode harness:
	- Tagged world objects with "battle" create an engage prompt.
	- Tagged world objects with "battleE" create an exit prompt.
	- Engage requests card-hand startup through CardHand bootstrap.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local bootstrap = script.Parent:WaitForChild("bootstrap")
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))

local cardHandFolder = script.Parent:WaitForChild("ui"):WaitForChild("CardHand")
local CardHandConfig = require(cardHandFolder:WaitForChild("CardHandConfig"))
local Master = CardHandConfig.Master

--- Design px at `CardHandMaster.REFERENCE_*`; scaled like the card hand via `computeUiScale`.
local ENGAGE_BTN_WIDTH = 180
local ENGAGE_BTN_HEIGHT = 56
local ENGAGE_TEXT_SIZE = 22

local localPlayer = Players.LocalPlayer

local ENTER_TAG = "battle"
local EXIT_TAG = "battleE"
local PROMPT_KEY = Enum.KeyCode.E
local MAX_DISTANCE = 14
--- Matches server `ENGAGE_REQUEST_COOLDOWN` in BattleNetwork (party join uses joinSessionId and skips server throttle).
local ENGAGE_CLIENT_COOLDOWN = 2.5

local boundPrompts: { [ProximityPrompt]: boolean } = {}
local engageState: { [string]: any } = {
	engageReady = false,
}
local engageButton: TextButton? = nil
local engageUiScale: UIScale? = nil
local engageLayoutRootJanitor: any = nil
local engageLayoutVpJanitor: any = nil
local engageCooldownUntil = 0.0
local engageCooldownTicker: RBXScriptConnection? = nil

local function engageCooldownLeft(): number
	return math.max(0, engageCooldownUntil - os.clock())
end

local refreshEngageButton: () -> ()

local function refreshEngageUiScale()
	if not engageUiScale then
		return
	end
	local cam = Workspace.CurrentCamera
	if cam then
		engageUiScale.Scale = CardHandConfig.computeUiScale(cam.ViewportSize)
	else
		engageUiScale.Scale = 1
	end
end

local function hookEngageViewportCamera(cam: Camera?)
	if engageLayoutVpJanitor then
		engageLayoutVpJanitor:Cleanup()
	else
		engageLayoutVpJanitor = Janitor.new()
	end
	if cam then
		engageLayoutVpJanitor:Add(cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshEngageUiScale), "Disconnect")
	end
	refreshEngageUiScale()
end

local function resolveAttachPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart
		end
		return inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function getOrCreatePrompt(parent: BasePart, name: string, objectText: string, actionText: string): ProximityPrompt
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("ProximityPrompt") then
		return existing
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.KeyboardKeyCode = PROMPT_KEY
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = MAX_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function bindPrompt(prompt: ProximityPrompt, callback: () -> ())
	if boundPrompts[prompt] then
		return
	end
	boundPrompts[prompt] = true
	prompt.Triggered:Connect(function(player: Player)
		if player ~= localPlayer then
			return
		end
		callback()
	end)
end

local function enterBattle(encounterMonsterId: string?, worldHint: { [string]: any }?)
	CardHandBootstrap.start(encounterMonsterId, worldHint)
end

local function exitBattle()
	CardHandBootstrap.stop()
end

local function ensureEngageButton(): TextButton
	if engageButton and engageButton.Parent then
		return engageButton
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "BattleEngageUI"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.IgnoreGuiInset = false
	--- Sit above other gameplay ScreenGuis (default 0); full-screen UIScale on a 1×1 root breaks top-right layout.
	screen.DisplayOrder = 50
	screen.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "EngageLayoutRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = screen

	local holder = Instance.new("Frame")
	holder.Name = "EngageTopRight"
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = UDim2.new(1, -Master.HUD_SIDE_INSET, 0, Master.HUD_SIDE_INSET)
	holder.Size = UDim2.fromOffset(ENGAGE_BTN_WIDTH, ENGAGE_BTN_HEIGHT)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Parent = root

	--- Scale only the button cluster (same idea as `HandBar` + UIScale in HandApp), not the full-screen frame.
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = holder
	engageUiScale = uiScale

	local btn = Instance.new("TextButton")
	btn.Name = "EngageButton"
	btn.Size = UDim2.fromScale(1, 1)
	btn.Position = UDim2.fromScale(0, 0)
	btn.Text = "Engage Battle"
	btn.TextSize = ENGAGE_TEXT_SIZE
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(244, 247, 255)
	btn.BackgroundColor3 = Color3.fromRGB(165, 70, 70)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Visible = false
	btn.Parent = holder

	if engageLayoutRootJanitor then
		engageLayoutRootJanitor:Destroy()
	end
	engageLayoutRootJanitor = Janitor.new()
	engageLayoutRootJanitor:Add(
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			hookEngageViewportCamera(Workspace.CurrentCamera)
		end),
		"Disconnect"
	)
	hookEngageViewportCamera(Workspace.CurrentCamera)

	btn.Activated:Connect(function()
		if engageState.engageReady ~= true then
			return
		end
		if engageCooldownLeft() > 0 then
			return
		end
		engageCooldownUntil = os.clock() + ENGAGE_CLIENT_COOLDOWN
		if engageCooldownTicker then
			engageCooldownTicker:Disconnect()
			engageCooldownTicker = nil
		end
		engageCooldownTicker = RunService.Heartbeat:Connect(function()
			refreshEngageButton()
			if engageCooldownLeft() <= 1e-4 then
				if engageCooldownTicker then
					engageCooldownTicker:Disconnect()
					engageCooldownTicker = nil
				end
			end
		end)
		enterBattle(engageState.nearestMonsterId, {
			requestedBattleTargetId = engageState.nearestBattleTargetId,
			requestedMonsterId = engageState.nearestMonsterId,
			requestedTargetIds = engageState.candidateTargetIds,
			requestedZoneId = engageState.zoneId,
		})
	end)

	engageButton = btn
	return btn
end

refreshEngageButton = function()
	local btn = ensureEngageButton()
	local cd = engageCooldownLeft()
	local ready = engageState.engageReady == true
	btn.Visible = ready
	btn.Active = ready and cd <= 1e-4
	if not ready then
		btn.BackgroundColor3 = Color3.fromRGB(165, 70, 70)
		return
	end
	if cd > 0 then
		btn.Text = ("Engage (%.1fs)"):format(cd)
		btn.BackgroundColor3 = Color3.fromRGB(72, 72, 82)
		btn.AutoButtonColor = false
		return
	end
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = Color3.fromRGB(165, 70, 70)
	if type(engageState.candidateCount) == "number" and engageState.candidateCount > 1 then
		btn.Text = ("Engage Battle (+%d)"):format(engageState.candidateCount - 1)
	else
		btn.Text = "Engage Battle"
	end
end

local function wireTaggedInstance(inst: Instance, mode: "enter" | "exit")
	local part = resolveAttachPart(inst)
	if not part then
		return
	end
	local promptName = if mode == "enter" then "BattleEnterPrompt" else "BattleExitPrompt"
	local objectText = if mode == "enter" then "Battle zone" else "Battle exit"
	local actionText = if mode == "enter" then "Scout (E)" else "Leave (E)"
	local prompt = getOrCreatePrompt(part, promptName, objectText, actionText)
	if mode == "enter" then
		bindPrompt(prompt, function()
			local monsterId = inst:GetAttribute("MonsterId")
			enterBattle(if typeof(monsterId) == "string" then monsterId else nil, nil)
		end)
	else
		bindPrompt(prompt, exitBattle)
	end
end

local function onEnterTagged(inst: Instance)
	wireTaggedInstance(inst, "enter")
end

local function onExitTagged(inst: Instance)
	wireTaggedInstance(inst, "exit")
end

for _, inst in CollectionService:GetTagged(ENTER_TAG) do
	onEnterTagged(inst)
end
for _, inst in CollectionService:GetTagged(EXIT_TAG) do
	onExitTagged(inst)
end

CollectionService:GetInstanceAddedSignal(ENTER_TAG):Connect(onEnterTagged)
CollectionService:GetInstanceAddedSignal(EXIT_TAG):Connect(onExitTagged)

do
	local engageRemote = ReplicatedStorage:FindFirstChild("BattleEngageStateUpdated")
	if engageRemote and engageRemote:IsA("RemoteEvent") then
		(engageRemote :: RemoteEvent).OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				engageState = { engageReady = false }
			else
				engageState = payload
			end
			refreshEngageButton()
		end)
	end
	refreshEngageButton()
end
