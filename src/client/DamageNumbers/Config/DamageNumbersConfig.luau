local Config = {}

-- Shared face for all floating damage / pickup numbers (matches Studio FontFace: Press Start 2P, Bold, Normal).
local DAMAGE_NUMBER_FONT_FACE = Font.new(
	"rbxasset://fonts/families/PressStart2P.json",
	Enum.FontWeight.Bold,
	Enum.FontStyle.Normal
)
Config.defaultFontFace = DAMAGE_NUMBER_FONT_FACE

-- Master: false disables rotation wiggle for every preset. Per-spawn `WiggleEnabled = true` in spawn options still forces it on for that spawn only.
Config.wiggleEnabled = true

Config.presets = {
	NormalDamage = {
		LifeTime = 3.5,
		RiseTime = 3.5,
		FadeDelay = 1.5,
		OffsetDistance = 3.5,
		EaseType = Enum.EasingStyle.Quad,
		TextColor3 = Color3.fromRGB(255, 235, 175),
		StrokeColor3 = Color3.fromRGB(25, 25, 25),
		HighlightColor3 = Color3.fromRGB(255, 255, 255),
		FadeColor3 = Color3.fromRGB(255, 180, 120),
		WiggleAmplitude = 3,
		WiggleFrequency = 9,
		WiggleEnabled = false,
		RainbowFlicker = false,
		RainbowFlickerSpeed = 0,
		FontFace = DAMAGE_NUMBER_FONT_FACE,
		TextSize = 165,
		BillboardSize = UDim2.fromOffset(88, 42),
		BaseOffsetX = 0,
		BaseOffsetY = 2.2,
		MaxDistance = 140,
		-- Distance limits are deprecated; DistanceStep > 0 helps CurrentDistance drive them (see DamageNumbers init header).
		BillboardDistanceStep = 1,
		BillboardDistanceLowerLimit = 12,
		BillboardDistanceUpperLimit = 90,
		DisplayOrder = 1,
	},
	-- Wiggle + color/size tracks below are for direct `DamageNumbers.spawn(..., "CriticalDamage")` only.
	-- Battle crits use `spawnService.criticalSpawnWiggle` + `criticalSpawnPresentation` instead.
	CriticalDamage = {
		LifeTime = 4.05,
		RiseTime = 4.7,
		FadeDelay = 3.5,
		OffsetDistance = 4.2,
		EaseType = Enum.EasingStyle.Quart,
		TextColor3 = Color3.fromRGB(255, 110, 110),
		StrokeColor3 = Color3.fromRGB(35, 0, 0),
		HighlightColor3 = Color3.fromRGB(255, 190, 140),
		FadeColor3 = Color3.fromRGB(255, 120, 90),
		WiggleAmplitude = 0.1,
		WiggleFrequency = 0.1,
		WiggleEnabled = true,
		SnappyWiggle = true,
		RainbowFlicker = true,
		RainbowFlickerSpeed = 1.8,
		-- Multipliers of merged TextSize (≈20/54/26 when effective size ≈40).
		TextSizeOverLifeTime = { 1.0, 1.85 },
		ColorListOverLifeTime = {
			Color3.fromRGB(255, 120, 115),
			Color3.fromRGB(138, 66, 255),
			Color3.fromRGB(81, 255, 65),
		},
		LoopColorList = true,
		ColorLoopDurationSec = 0.65,
		FontFace = DAMAGE_NUMBER_FONT_FACE,
		TextSize = 65,
		BillboardSize = UDim2.fromOffset(108, 52),
		BaseOffsetX = 0,
		BaseOffsetY = 2.35,
		MaxDistance = 160,
		BillboardDistanceStep = 1,
		BillboardDistanceLowerLimit = 12,
		BillboardDistanceUpperLimit = 90,
		DisplayOrder = 1,
	},
	CoinValue = {
		LifeTime = 1.85,
		RiseTime = 0.6,
		FadeDelay = 0.42,
		OffsetDistance = 3.1,
		EaseType = Enum.EasingStyle.Sine,
		TextColor3 = Color3.fromRGB(255, 225, 85),
		StrokeColor3 = Color3.fromRGB(50, 30, 0),
		HighlightColor3 = Color3.fromRGB(255, 250, 180),
		FadeColor3 = Color3.fromRGB(240, 185, 80),
		WiggleAmplitude = 2.5,
		WiggleFrequency = 8,
		WiggleEnabled = true,
		RainbowFlicker = false,
		RainbowFlickerSpeed = 0,
		FontFace = DAMAGE_NUMBER_FONT_FACE,
		TextSize = 30,
		BillboardSize = UDim2.fromOffset(84, 40),
		BaseOffsetX = 0,
		BaseOffsetY = 2.15,
		MaxDistance = 130,
		BillboardDistanceStep = 1,
		BillboardDistanceLowerLimit = 12,
		BillboardDistanceUpperLimit = 90,
		DisplayOrder = 1,
	},
	DiamondValue = {
		LifeTime = 0.95,
		RiseTime = 0.7,
		FadeDelay = 0.48,
		OffsetDistance = 3.6,
		EaseType = Enum.EasingStyle.Cubic,
		TextColor3 = Color3.fromRGB(130, 230, 255),
		StrokeColor3 = Color3.fromRGB(0, 40, 65),
		HighlightColor3 = Color3.fromRGB(220, 255, 255),
		FadeColor3 = Color3.fromRGB(120, 180, 255),
		WiggleAmplitude = 3.2,
		WiggleFrequency = 10,
		WiggleEnabled = true,
		RainbowFlicker = false,
		RainbowFlickerSpeed = 0,
		FontFace = DAMAGE_NUMBER_FONT_FACE,
		TextSize = 32,
		BillboardSize = UDim2.fromOffset(90, 42),
		BaseOffsetX = 0,
		BaseOffsetY = 2.2,
		MaxDistance = 145,
		BillboardDistanceStep = 1,
		BillboardDistanceLowerLimit = 12,
		BillboardDistanceUpperLimit = 90,
		DisplayOrder = 1,
	},
}

Config.spawnService = {
	movementByContext = {
		monster = {
			BaseOffsetY = 4.0,
			-- Multiplier on preset NormalDamage / CriticalDamage `.TextSize` (was ~34 vs 65).
			TextSizeScale = 34 / 65,
			StrokeColor3 = Color3.fromRGB(45, 10, 14),
			WiggleAmplitude = 4,
			WiggleFrequency = 9.5,
		},
		player = {
			BaseOffsetY = 2.75,
			TextSizeScale = 32 / 65,
			StrokeColor3 = Color3.fromRGB(45, 10, 14),
			WiggleAmplitude = 4,
			WiggleFrequency = 9.5,
		},
		summon = {
			BaseOffsetY = 2.75,
			TextSizeScale = 32 / 65,
			StrokeColor3 = Color3.fromRGB(45, 10, 14),
			WiggleAmplitude = 4,
			WiggleFrequency = 9.5,
		},
	},
	criticalMovementOverride = {
		BaseOffsetY = 3.2,
		-- Crit: scale preset CriticalDamage `.TextSize` only (ignores context scale; was flat ~40 vs 38).
		TextSizeScale = 40 / 38,
		StrokeColor3 = Color3.fromRGB(45, 10, 14),
	},
	--[[
		Rotation snappy / sine + rainbow for **battle critical** numbers only (`SpawnNumberService`, mocktest X).
		Applied after `criticalMovementOverride`; not read from `presets.CriticalDamage`.
	]]
	criticalSpawnWiggle = {
		WiggleEnabled = true,
		WiggleAmplitude = 10,
		WiggleFrequency = 10,
		SnappyWiggle = true,
		RainbowFlicker = false,
		RainbowFlickerSpeed = 2.2,
	},
	--[[
		Battle crit size + color-list animation (`SpawnNumberService`). Applied as spawn overrides so it does not
		stay tied to `presets.CriticalDamage` (which is easy to edit by mistake). Slow `ColorLoopDurationSec` if
		rotation wiggle feels invisible next to fast color cycling.
	]]
	criticalSpawnPresentation = {
		TextSizeOverLifeTime = { 1.0, 1.85 },
		ColorListOverLifeTime = {
			Color3.fromRGB(255, 120, 115),
			Color3.fromRGB(138, 66, 255),
			Color3.fromRGB(81, 255, 65),
		},
		LoopColorList = true,
		ColorLoopDurationSec = 0.65,
	},
	normalGradient = {
		{ at = 0, text = Color3.fromRGB(255, 98, 102), highlight = Color3.fromRGB(255, 155, 160), fade = Color3.fromRGB(255, 125, 110) },
		{ at = 120, text = Color3.fromRGB(255, 86, 90), highlight = Color3.fromRGB(255, 145, 150), fade = Color3.fromRGB(255, 116, 102) },
		{ at = 280, text = Color3.fromRGB(255, 70, 78), highlight = Color3.fromRGB(255, 135, 146), fade = Color3.fromRGB(255, 104, 96) },
		{ at = 520, text = Color3.fromRGB(255, 58, 68), highlight = Color3.fromRGB(255, 120, 136), fade = Color3.fromRGB(255, 92, 86) },
		{ at = 900, text = Color3.fromRGB(255, 45, 56), highlight = Color3.fromRGB(255, 108, 124), fade = Color3.fromRGB(245, 80, 76) },
	},
	criticalGradient = {
		{ at = 0, text = Color3.fromRGB(255, 120, 115), highlight = Color3.fromRGB(255, 176, 150), fade = Color3.fromRGB(255, 132, 108) },
		{ at = 150, text = Color3.fromRGB(255, 100, 92), highlight = Color3.fromRGB(255, 166, 138), fade = Color3.fromRGB(255, 122, 98) },
		{ at = 360, text = Color3.fromRGB(255, 88, 82), highlight = Color3.fromRGB(255, 155, 130), fade = Color3.fromRGB(255, 112, 90) },
		{ at = 700, text = Color3.fromRGB(255, 74, 70), highlight = Color3.fromRGB(255, 140, 122), fade = Color3.fromRGB(245, 96, 80) },
		{ at = 1200, text = Color3.fromRGB(245, 60, 62), highlight = Color3.fromRGB(255, 130, 116), fade = Color3.fromRGB(236, 86, 74) },
	},
}

return Config
