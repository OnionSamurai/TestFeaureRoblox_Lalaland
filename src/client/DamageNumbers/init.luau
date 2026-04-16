local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local NormalDamage = require(script:WaitForChild("Config"):WaitForChild("NormalDamage"))
local CriticalDamage = require(script:WaitForChild("Config"):WaitForChild("CriticalDamage"))
local CoinValue = require(script:WaitForChild("Config"):WaitForChild("CoinValue"))
local DiamondValue = require(script:WaitForChild("Config"):WaitForChild("DiamondValue"))

export type JanitorLike = {
	Add: (self: JanitorLike, object: any, methodName: string?) -> (),
	LinkToInstance: (self: JanitorLike, instance: Instance) -> (),
}

export type DamageNumberConfig = {
	LifeTime: number,
	RiseTime: number,
	FadeDelay: number,
	FadeTime: number,
	OffsetDistance: number,
	EaseType: Enum.EasingStyle,
	TextColor3: Color3,
	StrokeColor3: Color3,
	HighlightColor3: Color3,
	FadeColor3: Color3,
	WiggleAmplitude: number,
	WiggleFrequency: number,
	RainbowFlicker: boolean,
	RainbowFlickerSpeed: number,
	Font: Enum.Font,
	TextSize: number,
	BillboardSize: UDim2,
	BaseOffsetX: number,
	BaseOffsetY: number,
	MaxDistance: number,
}

export type SpawnOptions = {
	LifeTime: number?,
	RiseTime: number?,
	FadeDelay: number?,
	FadeTime: number?,
	OffsetDistance: number?,
	EaseType: Enum.EasingStyle?,
	TextColor3: Color3?,
	StrokeColor3: Color3?,
	HighlightColor3: Color3?,
	FadeColor3: Color3?,
	WiggleAmplitude: number?,
	WiggleFrequency: number?,
	RainbowFlicker: boolean?,
	RainbowFlickerSpeed: number?,
	Font: Enum.Font?,
	TextSize: number?,
	BillboardSize: UDim2?,
	BaseOffsetX: number?,
	BaseOffsetY: number?,
	MaxDistance: number?,
}

local PRESETS: { [string]: DamageNumberConfig } = {
	NormalDamage = NormalDamage,
	CriticalDamage = CriticalDamage,
	CoinValue = CoinValue,
	DiamondValue = DiamondValue,
}

local ROW_SPACING_X = 0.85

local function resolveTargetPart(target: Instance): BasePart?
	if target:IsA("BasePart") then
		return target
	end

	if target:IsA("Attachment") then
		local parent = target.Parent
		if parent and parent:IsA("BasePart") then
			return parent
		end
	end

	if target:IsA("Model") then
		local root = target:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end
		if target.PrimaryPart then
			return target.PrimaryPart
		end
		local firstPart = target:FindFirstChildWhichIsA("BasePart", true)
		if firstPart then
			return firstPart
		end
	end

	return nil
end

local function mergeConfig(preset: DamageNumberConfig, options: SpawnOptions?): DamageNumberConfig
	if not options then
		return preset
	end

	local merged: DamageNumberConfig = {
		LifeTime = options.LifeTime or preset.LifeTime,
		RiseTime = options.RiseTime or preset.RiseTime,
		FadeDelay = options.FadeDelay or preset.FadeDelay,
		FadeTime = options.FadeTime or preset.FadeTime,
		OffsetDistance = options.OffsetDistance or preset.OffsetDistance,
		EaseType = options.EaseType or preset.EaseType,
		TextColor3 = options.TextColor3 or preset.TextColor3,
		StrokeColor3 = options.StrokeColor3 or preset.StrokeColor3,
		HighlightColor3 = options.HighlightColor3 or preset.HighlightColor3,
		FadeColor3 = options.FadeColor3 or preset.FadeColor3,
		WiggleAmplitude = options.WiggleAmplitude or preset.WiggleAmplitude,
		WiggleFrequency = options.WiggleFrequency or preset.WiggleFrequency,
		RainbowFlicker = if options.RainbowFlicker == nil then preset.RainbowFlicker else options.RainbowFlicker,
		RainbowFlickerSpeed = options.RainbowFlickerSpeed or preset.RainbowFlickerSpeed,
		Font = options.Font or preset.Font,
		TextSize = options.TextSize or preset.TextSize,
		BillboardSize = options.BillboardSize or preset.BillboardSize,
		BaseOffsetX = options.BaseOffsetX or preset.BaseOffsetX,
		BaseOffsetY = options.BaseOffsetY or preset.BaseOffsetY,
		MaxDistance = options.MaxDistance or preset.MaxDistance,
	}

	return merged
end

local function getOrCreateJanitor(targetPart: BasePart, externalJanitor: JanitorLike?): JanitorLike
	if externalJanitor then
		return externalJanitor
	end

	local janitor = Janitor.new()
	local model = targetPart:FindFirstAncestorOfClass("Model")
	if model then
		janitor:LinkToInstance(model)
	else
		janitor:LinkToInstance(targetPart)
	end
	return janitor
end

local function spawnOne(
	targetPart: BasePart,
	text: string,
	offset: Vector3,
	config: DamageNumberConfig,
	janitor: JanitorLike
)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DamageNumber"
	billboard.AlwaysOnTop = true
	billboard.Size = config.BillboardSize
	billboard.StudsOffset = offset
	billboard.MaxDistance = config.MaxDistance
	billboard.LightInfluence = 0
	billboard.Parent = targetPart

	local label = Instance.new("TextLabel")
	label.Name = "Value"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = config.TextColor3
	label.TextScaled = true
	label.TextSize = config.TextSize
	label.Font = config.Font
	label.TextTransparency = 0
	label.TextStrokeColor3 = config.StrokeColor3
	label.TextStrokeTransparency = 0.42
	label.Parent = billboard

	janitor:Add(billboard, "Destroy")

	local riseTweenInfo = TweenInfo.new(config.RiseTime, config.EaseType, Enum.EasingDirection.Out)
	local riseTween = TweenService:Create(
		billboard,
		riseTweenInfo,
		{ StudsOffset = offset + Vector3.new(0, config.OffsetDistance, 0) }
	)

	local fadeDelay = math.clamp(config.FadeDelay, 0, math.max(config.LifeTime - 0.05, 0))
	local fadeDuration = math.max(config.FadeTime, 0.05)
	local fadeTweenInfo =
		TweenInfo.new(fadeDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, fadeDelay)
	local fadeTween = TweenService:Create(label, fadeTweenInfo, {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		TextColor3 = config.FadeColor3,
	})

	janitor:Add(riseTween, "Cancel")
	janitor:Add(fadeTween, "Cancel")

	local wobbleSeed = math.random() * math.pi * 2
	local wobbleConn = RunService.RenderStepped:Connect(function(t)
		local wave = math.sin((t * config.WiggleFrequency) + wobbleSeed)
		label.Rotation = wave * config.WiggleAmplitude

		if config.RainbowFlicker then
			local hue = (t * config.RainbowFlickerSpeed + wobbleSeed) % 1
			label.TextColor3 = Color3.fromHSV(hue, 0.95, 1)
		else
			local colorMix = 0.5 + 0.5 * math.sin((t * (config.WiggleFrequency * 0.7)) + wobbleSeed)
			label.TextColor3 = config.TextColor3:Lerp(config.HighlightColor3, colorMix * 0.35)
		end
	end)
	janitor:Add(wobbleConn, "Disconnect")

	fadeTween.Completed:Once(function()
		if billboard.Parent then
			billboard:Destroy()
		end
	end)

	riseTween:Play()
	fadeTween:Play()
end

local DamageNumbers = {}

function DamageNumbers.spawn(
	target: Instance,
	value: number | string,
	presetName: string?,
	options: SpawnOptions?,
	externalJanitor: JanitorLike?
): boolean
	local targetPart = resolveTargetPart(target)
	if not targetPart then
		return false
	end

	local preset = PRESETS[presetName or "NormalDamage"] or PRESETS.NormalDamage
	local config = mergeConfig(preset, options)
	local janitor = getOrCreateJanitor(targetPart, externalJanitor)
	local offset = Vector3.new(config.BaseOffsetX, config.BaseOffsetY, 0)

	spawnOne(targetPart, tostring(value), offset, config, janitor)
	return true
end

function DamageNumbers.spawnRow(
	target: Instance,
	values: { number | string },
	presetName: string?,
	options: SpawnOptions?,
	externalJanitor: JanitorLike?
): boolean
	local targetPart = resolveTargetPart(target)
	if not targetPart then
		return false
	end
	if #values == 0 then
		return true
	end

	local preset = PRESETS[presetName or "NormalDamage"] or PRESETS.NormalDamage
	local config = mergeConfig(preset, options)
	local janitor = getOrCreateJanitor(targetPart, externalJanitor)
	local centerIndex = (#values + 1) / 2

	for i, value in ipairs(values) do
		local x = (i - centerIndex) * ROW_SPACING_X
		local offset = Vector3.new(x, config.BaseOffsetY, 0)
		spawnOne(targetPart, tostring(value), offset, config, janitor)
	end

	return true
end

function DamageNumbers.getPreset(name: string): DamageNumberConfig?
	return PRESETS[name]
end

function DamageNumbers.getPresets(): { [string]: DamageNumberConfig }
	return PRESETS
end

return DamageNumbers
