--[[
	Client battle-mode harness (mocktest / dev Rojo only):
	- Tagged world objects with **"battleradius"** or legacy **"battle"** create a zone enter proximity prompt (Scout).
	- Tagged world objects with "battleE" create an exit prompt.

	Real flow: server `BattleradiusProximityBattleStarter` + `BattleradiusProximityBattleConfig`.
	Mock pillars use `BattleRadiusSpawnMocktest` only.

	Disable: Workspace `Mocktest_BattleModeHarness` = false (`MocktestPolicy`).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.BattleModeHarness) then
	return
end

local mocktestRoot = script.Parent.Parent
local clientRoot = mocktestRoot.Parent:WaitForChild("Client")
local CardHandBootstrap = require(clientRoot:WaitForChild("bootstrap"):WaitForChild("CardHand"))

local localPlayer = Players.LocalPlayer

local ENTER_TAGS = { "battleradius", "battle" } :: { string }
local EXIT_TAG = "battleE"
local PROMPT_KEY = Enum.KeyCode.E
local MAX_DISTANCE = 14

local boundPrompts: { [ProximityPrompt]: boolean } = {}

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
	if CardHandBootstrap.exitBattle then
		CardHandBootstrap.exitBattle()
	elseif CardHandBootstrap.exitBattleRetainPartyHud then
		CardHandBootstrap.exitBattleRetainPartyHud()
	else
		CardHandBootstrap.stop()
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

for _, enterTag in ENTER_TAGS do
	for _, inst in CollectionService:GetTagged(enterTag) do
		onEnterTagged(inst)
	end
	CollectionService:GetInstanceAddedSignal(enterTag):Connect(onEnterTagged)
end
for _, inst in CollectionService:GetTagged(EXIT_TAG) do
	onExitTagged(inst)
end

CollectionService:GetInstanceAddedSignal(EXIT_TAG):Connect(onExitTagged)
