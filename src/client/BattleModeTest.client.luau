--[[
	Client battle-mode harness:
	- Tagged world objects with "battle" create an engage prompt.
	- Tagged world objects with "battleE" create an exit prompt.
	- Engage requests card-hand startup through CardHand bootstrap.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local bootstrap = script.Parent:WaitForChild("bootstrap")
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))

local localPlayer = Players.LocalPlayer

local ENTER_TAG = "battle"
local EXIT_TAG = "battleE"
local PROMPT_KEY = Enum.KeyCode.E
local MAX_DISTANCE = 14

local boundPrompts: { [ProximityPrompt]: boolean } = {}
local engageState: { [string]: any } = {
	engageReady = false,
}
local engageButton: TextButton? = nil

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
	screen.Parent = playerGui

	local btn = Instance.new("TextButton")
	btn.Name = "EngageButton"
	btn.Size = UDim2.fromOffset(180, 56)
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.new(0.5, 0, 1, -130)
	btn.Text = "Engage Battle"
	btn.TextSize = 22
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(244, 247, 255)
	btn.BackgroundColor3 = Color3.fromRGB(165, 70, 70)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Visible = false
	btn.Parent = screen

	btn.Activated:Connect(function()
		if engageState.engageReady ~= true then
			return
		end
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

local function refreshEngageButton()
	local btn = ensureEngageButton()
	btn.Visible = engageState.engageReady == true
	if engageState.engageReady == true and type(engageState.candidateCount) == "number" and engageState.candidateCount > 1 then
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
