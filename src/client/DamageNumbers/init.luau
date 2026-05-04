local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local CritWiggleDebugTrace = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("CritWiggleDebugTrace")
)
local DamageNumbersConfig = require(script:WaitForChild("Config"):WaitForChild("DamageNumbersConfig"))

export type JanitorLike = {
	Add: (self: JanitorLike, object: any, methodName: string?) -> (),
	LinkToInstance: (self: JanitorLike, instance: Instance) -> (),
}

--[[
	Config reference (field meanings; tune in `Config/*.luau`):

	LifeTime — total seconds until the number is gone; fade tween ends at this time (cleanup on fade complete).
	RiseTime — tween duration for StudsOffset moving up by OffsetDistance studs.
	FadeDelay — seconds after spawn before fade tween starts (clamped to fit LifeTime).
	Fade-out duration — LifeTime − FadeDelay after clamping (no separate FadeTime).
	OffsetDistance — studs the billboard rises along local Y from start offset.
	EaseType — easing style for the rise tween only.
	TextColor3 / StrokeColor3 / HighlightColor3 / FadeColor3 — base colors; fade tweens TextColor3
	  toward FadeColor3 unless ColorListOverLifeTime is set (then fade keeps color list live).
	BaseOffsetX / BaseOffsetY — BillboardGui.StudsOffset in studs (X = sideways, Y = up from anchor).
	MaxDistance — BillboardGui.MaxDistance; beyond this distance from camera the gui stops drawing.

	BillboardGui.Size (Roblox creator docs): offset components behave like GuiObject; scale components are stud size in 3D.
	  With offset-based BillboardSize (this module’s presets), the usual read is: camera far → number reads larger on
	  screen; camera close → smaller — opposite of “world-locked” perspective. To steer that, use scale-based Size,
	  deprecated DistanceLowerLimit / DistanceUpperLimit, or manual Heartbeat sizing from camera distance (devforum
	  thread “BillboardGui Growing and Shrinking with Distance”, 2649144).

	BillboardDistanceStep — BillboardGui.DistanceStep. Creator docs: CurrentDistance’s Changed only runs when this is
	  > 0; limits key off CurrentDistance, so keep this > 0 (e.g. 1) when using the distance limits below.

	BillboardDistanceLowerLimit / BillboardDistanceUpperLimit — deprecated BillboardGui clamps vs camera distance
	  (studs). LowerLimit: below this distance, stop scaling “larger” than at that distance. UpperLimit (≥ 0): beyond
	  this distance, stop scaling “smaller” than at that distance; < 0 disables upper clamp (Roblox default -1).
	  Forum reports limits misbehaving unless DistanceStep > 0; if still ineffective, use manual RunService sizing.
	WiggleAmplitude — degrees of label rotation (sine mode) or ±degrees (SnappyWiggle).
	WiggleFrequency — sine: angular speed factor; SnappyWiggle: full left↔right flips per second.
	WiggleEnabled — when false, label rotation stays 0 (amplitude/frequency ignored for tilt). SpawnOptions can override.
	  Module `DamageNumbersConfig.wiggleEnabled = false` turns wiggle off for all presets unless a spawn passes WiggleEnabled = true.
	SnappyWiggle — if true, rotation snaps between +WiggleAmplitude and -WiggleAmplitude (no sine tween).
	RainbowFlicker — cycles hue on label (ignored when ColorListOverLifeTime is set).
	RainbowFlickerSpeed — hue cycles per second scale for rainbow mode.
	TextSizeOverLifeTime — optional multipliers sampled along lifetime alpha 0→1; each sample is multiplied by TextSize (billboard scales with it).
	ColorListOverLifeTime — optional list of colors along alpha; LoopColorList + ColorLoopDurationSec for loops.
	FontFace — TextLabel.FontFace (rbxasset font family + weight + style).
]]
export type DamageNumberConfig = {
	LifeTime: number,
	RiseTime: number,
	FadeDelay: number,
	OffsetDistance: number,
	EaseType: Enum.EasingStyle,
	TextColor3: Color3,
	StrokeColor3: Color3,
	HighlightColor3: Color3,
	FadeColor3: Color3,
	WiggleAmplitude: number,
	WiggleFrequency: number,
	WiggleEnabled: boolean,
	SnappyWiggle: boolean?,
	RainbowFlicker: boolean,
	RainbowFlickerSpeed: number,
	FontFace: Font,
	TextSize: number,
	TextSizeOverLifeTime: { number }?,
	BillboardSize: UDim2,
	BaseOffsetX: number,
	BaseOffsetY: number,
	MaxDistance: number,
	BillboardDistanceStep: number,
	BillboardDistanceLowerLimit: number,
	BillboardDistanceUpperLimit: number,
	ColorListOverLifeTime: { Color3 }?,
	LoopColorList: boolean?,
	ColorLoopDurationSec: number?,
}

export type SpawnOptions = {
	LifeTime: number?,
	RiseTime: number?,
	FadeDelay: number?,
	OffsetDistance: number?,
	EaseType: Enum.EasingStyle?,
	TextColor3: Color3?,
	StrokeColor3: Color3?,
	HighlightColor3: Color3?,
	FadeColor3: Color3?,
	WiggleAmplitude: number?,
	WiggleFrequency: number?,
	WiggleEnabled: boolean?,
	SnappyWiggle: boolean?,
	RainbowFlicker: boolean?,
	RainbowFlickerSpeed: number?,
	FontFace: Font?,
	TextSize: number?,
	TextSizeOverLifeTime: { number }?,
	BillboardSize: UDim2?,
	BaseOffsetX: number?,
	BaseOffsetY: number?,
	MaxDistance: number?,
	BillboardDistanceStep: number?,
	BillboardDistanceLowerLimit: number?,
	BillboardDistanceUpperLimit: number?,
	ColorListOverLifeTime: { Color3 }?,
	LoopColorList: boolean?,
	ColorLoopDurationSec: number?,
}

local PRESETS: { [string]: DamageNumberConfig } = {
	NormalDamage = DamageNumbersConfig.presets.NormalDamage,
	CriticalDamage = DamageNumbersConfig.presets.CriticalDamage,
	CoinValue = DamageNumbersConfig.presets.CoinValue,
	DiamondValue = DamageNumbersConfig.presets.DiamondValue,
}

local ROW_SPACING_X = 0.85
local COMPACT_SUFFIXES = { "", "K", "M", "B", "T" }

local function trimTrailingZeroes(text: string): string
	return text:gsub("%.?0+$", "")
end

local function formatCompactNumber(value: number): string
	local sign = if value < 0 then "-" else ""
	local n = math.abs(value)
	local suffixIndex = 1

	while n >= 1000 and suffixIndex < #COMPACT_SUFFIXES do
		n /= 1000
		suffixIndex += 1
	end

	local decimals = 0
	if suffixIndex > 1 and n < 100 then
		decimals = 1
	end

	local numericText = if decimals > 0 then trimTrailingZeroes(string.format("%." .. tostring(decimals) .. "f", n))
		else tostring(math.floor(n + 0.5))
	return sign .. numericText .. COMPACT_SUFFIXES[suffixIndex]
end

local function formatDisplayValue(value: number | string): string
	if typeof(value) == "number" then
		return formatCompactNumber(value)
	end
	return tostring(value)
end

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
	local o = options or {}

	local merged: DamageNumberConfig = {
		LifeTime = o.LifeTime or preset.LifeTime,
		RiseTime = o.RiseTime or preset.RiseTime,
		FadeDelay = o.FadeDelay or preset.FadeDelay,
		OffsetDistance = o.OffsetDistance or preset.OffsetDistance,
		EaseType = o.EaseType or preset.EaseType,
		TextColor3 = o.TextColor3 or preset.TextColor3,
		StrokeColor3 = o.StrokeColor3 or preset.StrokeColor3,
		HighlightColor3 = o.HighlightColor3 or preset.HighlightColor3,
		FadeColor3 = o.FadeColor3 or preset.FadeColor3,
		WiggleAmplitude = if o.WiggleAmplitude ~= nil then o.WiggleAmplitude else preset.WiggleAmplitude,
		WiggleFrequency = if o.WiggleFrequency ~= nil then o.WiggleFrequency else preset.WiggleFrequency,
		WiggleEnabled = (function(): boolean
			if o.WiggleEnabled ~= nil then
				return o.WiggleEnabled
			end
			if DamageNumbersConfig.wiggleEnabled == false then
				return false
			end
			return preset.WiggleEnabled ~= false
		end)(),
		SnappyWiggle = if o.SnappyWiggle == nil then preset.SnappyWiggle else o.SnappyWiggle,
		RainbowFlicker = if o.RainbowFlicker == nil then preset.RainbowFlicker else o.RainbowFlicker,
		RainbowFlickerSpeed = if o.RainbowFlickerSpeed ~= nil then o.RainbowFlickerSpeed else preset.RainbowFlickerSpeed,
		FontFace = o.FontFace or preset.FontFace,
		TextSize = o.TextSize or preset.TextSize,
		TextSizeOverLifeTime = o.TextSizeOverLifeTime or preset.TextSizeOverLifeTime,
		BillboardSize = o.BillboardSize or preset.BillboardSize,
		BaseOffsetX = o.BaseOffsetX or preset.BaseOffsetX,
		BaseOffsetY = o.BaseOffsetY or preset.BaseOffsetY,
		MaxDistance = o.MaxDistance or preset.MaxDistance,
		BillboardDistanceStep = if o.BillboardDistanceStep ~= nil then o.BillboardDistanceStep else preset.BillboardDistanceStep,
		BillboardDistanceLowerLimit = if o.BillboardDistanceLowerLimit ~= nil
			then o.BillboardDistanceLowerLimit
			else preset.BillboardDistanceLowerLimit,
		BillboardDistanceUpperLimit = if o.BillboardDistanceUpperLimit ~= nil
			then o.BillboardDistanceUpperLimit
			else preset.BillboardDistanceUpperLimit,
		ColorListOverLifeTime = o.ColorListOverLifeTime or preset.ColorListOverLifeTime,
		LoopColorList = if o.LoopColorList == nil then preset.LoopColorList else o.LoopColorList,
		ColorLoopDurationSec = o.ColorLoopDurationSec or preset.ColorLoopDurationSec,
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
	local function sampleNumberTrack(values: { number }, alpha01: number): number
		if #values == 0 then
			return config.TextSize
		end
		if #values == 1 then
			return values[1]
		end
		local a = math.clamp(alpha01, 0, 1)
		local scaled = a * (#values - 1)
		local i0 = math.floor(scaled) + 1
		local i1 = math.min(i0 + 1, #values)
		local frac = scaled - math.floor(scaled)
		return values[i0] + (values[i1] - values[i0]) * frac
	end

	local function sampleColorTrack(values: { Color3 }, alpha01: number): Color3
		if #values == 0 then
			return config.TextColor3
		end
		if #values == 1 then
			return values[1]
		end
		local a = math.clamp(alpha01, 0, 1)
		local scaled = a * (#values - 1)
		local i0 = math.floor(scaled) + 1
		local i1 = math.min(i0 + 1, #values)
		local frac = scaled - math.floor(scaled)
		return values[i0]:Lerp(values[i1], frac)
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DamageNumber"
	billboard.AlwaysOnTop = true
	billboard.Size = config.BillboardSize
	billboard.StudsOffset = offset
	billboard.MaxDistance = config.MaxDistance
	billboard.DistanceStep = config.BillboardDistanceStep
	billboard.DistanceLowerLimit = config.BillboardDistanceLowerLimit
	-- Roblox: values < 0 ignore UpperLimit (default -1 = no cap on shrinking when far).
	billboard.DistanceUpperLimit = config.BillboardDistanceUpperLimit
	billboard.LightInfluence = 0
	billboard.Parent = targetPart

	local baseBillboardW = math.max(billboard.Size.X.Offset, 1)
	local baseBillboardH = math.max(billboard.Size.Y.Offset, 1)
	local textSizeScaleDenom = math.max(config.TextSize, 1)

	local label = Instance.new("TextLabel")
	label.Name = "Value"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = config.TextColor3
	label.TextScaled = false
	label.TextSize = config.TextSize
	label.FontFace = config.FontFace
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
	-- Fade completes at LifeTime: delay + duration == LifeTime (after FadeDelay clamp).
	local fadeDuration = math.max(config.LifeTime - fadeDelay, 0.001)
	local fadeTweenInfo =
		TweenInfo.new(fadeDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, fadeDelay)
	local useColorList = config.ColorListOverLifeTime ~= nil and #config.ColorListOverLifeTime > 0
	local fadeTween: Tween
	if useColorList then
		fadeTween = TweenService:Create(label, fadeTweenInfo, {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
	else
		fadeTween = TweenService:Create(label, fadeTweenInfo, {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
			TextColor3 = config.FadeColor3,
		})
	end

	janitor:Add(riseTween, "Cancel")
	janitor:Add(fadeTween, "Cancel")

	local wobbleSeed = math.random() * math.pi * 2
	local spawnedAt = os.clock()
	local wobbleConn = RunService.RenderStepped:Connect(function(t)
		local elapsed = math.max(0, os.clock() - spawnedAt)
		local lifeAlpha = if config.LifeTime > 0 then math.clamp(elapsed / config.LifeTime, 0, 1) else 1
		if config.WiggleEnabled then
			if config.SnappyWiggle == true then
				local flipsPerSec = math.max(config.WiggleFrequency, 0.01)
				local n = math.floor(elapsed * flipsPerSec)
				label.Rotation = if (n % 2) == 0 then config.WiggleAmplitude else -config.WiggleAmplitude
			else
				local wave = math.sin((t * config.WiggleFrequency) + wobbleSeed)
				label.Rotation = wave * config.WiggleAmplitude
			end
		else
			label.Rotation = 0
		end
		if config.TextSizeOverLifeTime and #config.TextSizeOverLifeTime > 0 then
			local mult = sampleNumberTrack(config.TextSizeOverLifeTime, lifeAlpha)
			local ts = mult * config.TextSize
			label.TextSize = ts
			local r = ts / textSizeScaleDenom
			billboard.Size = UDim2.fromOffset(baseBillboardW * r, baseBillboardH * r)
		else
			label.TextSize = config.TextSize
		end

		if config.ColorListOverLifeTime and #config.ColorListOverLifeTime > 0 then
			local colorAlpha = lifeAlpha
			if config.LoopColorList then
				local loopDur = math.max(config.ColorLoopDurationSec or 1, 0.05)
				colorAlpha = (elapsed % loopDur) / loopDur
			end
			label.TextColor3 = sampleColorTrack(config.ColorListOverLifeTime, colorAlpha)
		elseif config.RainbowFlicker then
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
	if CritWiggleDebugTrace.isEnabled() and presetName == "CriticalDamage" then
		local o = options or {}
		warn(
			("[DamageNumbers crit trace][after merge] presetName=%s | merged WiggleEnabled=%s SnappyWiggle=%s WiggleAmplitude=%s WiggleFrequency=%s | "
				.. "preset-only Amp=%s Freq=%s | options Amp=%s Freq=%s Snappy=%s WiggleEnabled=%s | global wiggleEnabled=%s"):format(
				tostring(presetName),
				tostring(config.WiggleEnabled),
				tostring(config.SnappyWiggle),
				tostring(config.WiggleAmplitude),
				tostring(config.WiggleFrequency),
				tostring(preset.WiggleAmplitude),
				tostring(preset.WiggleFrequency),
				tostring(o.WiggleAmplitude),
				tostring(o.WiggleFrequency),
				tostring(o.SnappyWiggle),
				tostring(o.WiggleEnabled),
				tostring(DamageNumbersConfig.wiggleEnabled)
			)
		)
	end
	local janitor = getOrCreateJanitor(targetPart, externalJanitor)
	local offset = Vector3.new(config.BaseOffsetX, config.BaseOffsetY, 0)

	spawnOne(targetPart, formatDisplayValue(value), offset, config, janitor)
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
		spawnOne(targetPart, formatDisplayValue(value), offset, config, janitor)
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
