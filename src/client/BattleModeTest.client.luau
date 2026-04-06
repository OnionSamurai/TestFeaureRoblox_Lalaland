--[[
	Test harness: enter / exit battle UI (card hand layer) via ProximityPrompt + E.

	Studio setup:
	- Tag a Part or Model (with PrimaryPart) with **battle** → prompt starts battle (mounts CardHand).
	- Tag another with **battleE** → prompt ends battle (destroys CardHand).

	Tags are CollectionService names (Attributes > Tags in Studio, or AddTag).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local bootstrap = script.Parent:WaitForChild("bootstrap")
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))

local localPlayer = Players.LocalPlayer

local ENTER_TAG = "battle"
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

local function enterBattle()
	CardHandBootstrap.start()
	print("[BattleModeTest] battle enter (CardHand mounted)")
end

local function exitBattle()
	CardHandBootstrap.stop()
	print("[BattleModeTest] battle exit (CardHand stopped)")
end

local function wireTaggedInstance(inst: Instance, mode: "enter" | "exit")
	local part = resolveAttachPart(inst)
	if not part then
		warn("[BattleModeTest] no BasePart for tagged instance:", inst:GetFullName())
		return
	end
	local promptName = if mode == "enter" then "BattleEnterPrompt" else "BattleExitPrompt"
	local objectText = if mode == "enter" then "Battle start" else "Battle exit"
	local actionText = if mode == "enter" then "Enter (E)" else "Leave (E)"
	local prompt = getOrCreatePrompt(part, promptName, objectText, actionText)
	if mode == "enter" then
		bindPrompt(prompt, enterBattle)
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
