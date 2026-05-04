--[[
	Battle-facing damage number spawn facade.
	Keeps callers insulated from direct DamageNumbers preset/config internals.
	Owns movement profiles + gradient map selection for battle number styles.

	`DamageNumbersConfig` is re-required inside `buildBehavior` so edits to `spawnService` hot-reload without
	needing to reload this module.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CritWiggleDebugTrace = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("CritWiggleDebugTrace")
)

local parentAsModule = if script.Parent:IsA("ModuleScript") then script.Parent else nil
local initModule = script.Parent:FindFirstChild("init")
if not initModule then
	initModule = script.Parent:FindFirstChild("Init")
end
if not initModule then
	initModule = script.Parent:WaitForChild("init", 3)
end
if not initModule and not parentAsModule then
	error("[SpawnNumberService] Missing required module: init")
end

local DamageNumbers = if parentAsModule then require(parentAsModule) else require(initModule)

local damageNumbersConfigModule = script.Parent:WaitForChild("Config"):WaitForChild("DamageNumbersConfig")

type GradientStop = {
	at: number,
	text: Color3,
	highlight: Color3,
	fade: Color3,
}

type StyleProfile = {
	BaseOffsetY: number?,
	--- Multiplier on the active preset's `TextSize` (battle tuning; crit uses `criticalMovementOverride.TextSizeScale` instead).
	TextSizeScale: number?,
	StrokeColor3: Color3?,
	WiggleAmplitude: number?,
	WiggleFrequency: number?,
	SnappyWiggle: boolean?,
	RainbowFlicker: boolean?,
	RainbowFlickerSpeed: number?,
}

export type SpawnMeta = {
	isCritical: boolean?,
}

export type SpawnContext = "monster" | "player" | "summon"

export type SpawnRequest = {
	context: SpawnContext,
	slotX: number?,
	meta: SpawnMeta?,
}

local SpawnNumberService = {}

local function requireSpawnService(): any
	return (require(damageNumbersConfigModule) :: any).spawnService
end

local function resolvePreset(meta: SpawnMeta?): string
	if meta and meta.isCritical == true then
		return "CriticalDamage"
	end
	return "NormalDamage"
end

local function pickGradient(stops: { GradientStop }, amount: number): GradientStop
	local n = math.max(0, amount)
	local chosen = stops[1]
	for _, stop in stops do
		if n >= stop.at then
			chosen = stop
		else
			break
		end
	end
	return chosen
end

local function buildBehavior(amount: number, request: SpawnRequest): any
	local spawnSvc = requireSpawnService()
	local MOVEMENT_PROFILE_BY_CONTEXT: { [SpawnContext]: StyleProfile } = spawnSvc.movementByContext
	local CRITICAL_MOVEMENT_OVERRIDE: StyleProfile = spawnSvc.criticalMovementOverride
	local CRITICAL_SPAWN_WIGGLE: { [string]: any }? = spawnSvc.criticalSpawnWiggle
	local CRITICAL_SPAWN_PRESENTATION: { [string]: any }? = spawnSvc.criticalSpawnPresentation
	local NORMAL_GRADIENT: { GradientStop } = spawnSvc.normalGradient
	local CRITICAL_GRADIENT: { GradientStop } = spawnSvc.criticalGradient

	local presetName = resolvePreset(request.meta)
	local presetConfig = DamageNumbers.getPreset(presetName)
	local baseTextSize = if presetConfig and presetConfig.TextSize > 0 then presetConfig.TextSize else 32
	local presetLife = if presetConfig and presetConfig.LifeTime > 0 then presetConfig.LifeTime else 1.5

	local profile = MOVEMENT_PROFILE_BY_CONTEXT[request.context] or MOVEMENT_PROFILE_BY_CONTEXT.player
	local contextScale = if typeof(profile.TextSizeScale) == "number" and profile.TextSizeScale > 0
		then profile.TextSizeScale
		else 1
	local useCritical = request.meta and request.meta.isCritical == true
	local scaleApplied = contextScale
	if useCritical then
		local critScaleRaw = CRITICAL_MOVEMENT_OVERRIDE.TextSizeScale
		if typeof(critScaleRaw) == "number" and critScaleRaw > 0 then
			scaleApplied = critScaleRaw
		end
	end
	local textSize = math.max(1, math.floor(baseTextSize * scaleApplied + 0.5))

	local out: { [string]: any } = {
		BaseOffsetY = profile.BaseOffsetY,
		BaseOffsetX = request.slotX or 0,
		TextSize = textSize,
		LifeTime = presetLife,
		StrokeColor3 = profile.StrokeColor3,
		WiggleAmplitude = profile.WiggleAmplitude,
		WiggleFrequency = profile.WiggleFrequency,
	}
	if useCritical then
		for key, value in CRITICAL_MOVEMENT_OVERRIDE do
			if key == "TextSizeScale" then
				continue
			end
			out[key] = value
		end
		local critWiggle = CRITICAL_SPAWN_WIGGLE
		if critWiggle then
			for key, value in critWiggle do
				out[key] = value
			end
		end
		local critPresentation = CRITICAL_SPAWN_PRESENTATION
		if critPresentation then
			for key, value in critPresentation do
				out[key] = value
			end
		end
	end
	local gradient = pickGradient(if useCritical then CRITICAL_GRADIENT else NORMAL_GRADIENT, amount)
	out.TextColor3 = gradient.text
	out.HighlightColor3 = gradient.highlight
	out.FadeColor3 = gradient.fade
	if useCritical and CritWiggleDebugTrace.isEnabled() then
		local cw = CRITICAL_SPAWN_WIGGLE
		local ampFromConfig = if cw and cw.WiggleAmplitude ~= nil then cw.WiggleAmplitude else "(no critSpawnWiggle.WiggleAmplitude)"
		local freqFromConfig = if cw and cw.WiggleFrequency ~= nil then cw.WiggleFrequency else "(no critSpawnWiggle.WiggleFrequency)"
		warn(
			("[DamageNumbers crit trace][buildBehavior] context=%s presetName=%s | profile WiggleAmp/Freq=%s/%s | "
				.. "critSpawnWiggle table=%s config Amp/Freq=%s/%s | final out WiggleEnabled=%s Snappy=%s Amp=%s Freq=%s"):format(
				request.context,
				presetName,
				tostring(profile.WiggleAmplitude),
				tostring(profile.WiggleFrequency),
				tostring(cw ~= nil),
				tostring(ampFromConfig),
				tostring(freqFromConfig),
				tostring(out.WiggleEnabled),
				tostring(out.SnappyWiggle),
				tostring(out.WiggleAmplitude),
				tostring(out.WiggleFrequency)
			)
		)
	end
	return out
end

local function resolveHostSnapshotCFrame(host: Instance): CFrame?
	if host:IsA("BasePart") then
		return host.CFrame
	elseif host:IsA("Model") then
		return host:GetPivot()
	end
	return nil
end

function SpawnNumberService.spawnOnHost(host: Instance, amount: number, request: SpawnRequest): ()
	local behavior = buildBehavior(amount, request)
	DamageNumbers.spawn(host, amount, resolvePreset(request.meta), behavior)
end

--- World-anchored snapshot: billboard does not follow the host if it moves after spawn.
function SpawnNumberService.spawnDetachedAtHostSnapshot(host: Instance, amount: number, request: SpawnRequest): ()
	local cf = resolveHostSnapshotCFrame(host)
	if not cf then
		return
	end
	SpawnNumberService.spawnDetachedAtCFrame(cf, amount, request)
end

function SpawnNumberService.spawnDetachedAtCFrame(cframe: CFrame, amount: number, request: SpawnRequest): ()
	local behavior = buildBehavior(amount, request)
	local anchor = Instance.new("Part")
	anchor.Name = "_DamageNumberAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = cframe
	anchor.Parent = Workspace

	DamageNumbers.spawn(anchor, amount, resolvePreset(request.meta), behavior)

	local life = if typeof(behavior.LifeTime) == "number" then math.max(0.2, behavior.LifeTime) else 1
	task.delay(life + 0.25, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

return SpawnNumberService
