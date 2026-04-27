--!strict
--[[
	Tweak companion summon default anchor (character-relative, studs from HumanoidRootPart).
	Used by `SummonFollowerLayout.computeIdealCFrame` (server SummonWorldVisuals).

	Axes (standing character): **up** = HRP UpVector, **back** = behind the character (-LookVector),
	**right** = HRP RightVector. Base position = HRP.Position + up*upStuds + (-look)*backStuds + right*rightStuds
	(then figure-8 in right/back plus optional up-layer wiggle, then noise).
]]

--- Figure-8 tuning while following the player; **battle** vs **ambient** (out-of-battle companion) presets.
export type SummonFollowMotionPreset = {
	fig8Speed: number,
	fig8Amplitude: number,
}

export type SummonFollowerConfig = {
	--- Studs above HRP along character up.
	anchorUpStuds: number,
	--- Studs behind HRP (world: opposite to LookVector from chest).
	anchorBackStuds: number,
	--- Studs along character right (+RightVector).
	anchorRightStuds: number,
	--- World look-at point: HRP.Position + up * this (studs) for CFrame.lookAt.
	lookAtUpStuds: number,
	--- Figure-8 when the summon is driven by **battle** session rows (`SummonWorldVisuals` battle loop).
	motionBattle: SummonFollowMotionPreset,
	--- Figure-8 when the summon is the **ambient** orb (player not in battle).
	motionAmbient: SummonFollowMotionPreset,
	--- Secondary lobe strength (multiplier on sin(2t) term, 0–1 typical).
	fig8SecondaryScale: number,
	--- Vertical wiggle along character **up**: amplitude multiplier vs `fig8Amplitude` (0 = flat XZ-style loop only).
	fig8VerticalScale: number,
	--- Extra jitter amplitude (studs); scaled math.noise output.
	noiseScale: number,
	--- Noise sample rate along time.
	noiseFreq: number,
	--- **Server only** (`SummonWorldVisuals`): CFrame update rate (1–60). Low values save CPU; clients smooth visually via `SummonVisualSmoother`.
	worldVisualTargetFps: number,
	--- **Client only** (`SummonVisualSmoother`): exponential follow time constant (seconds) for the cosmetic ghost toward the replicated orb. **Lower = snappier**, **higher = smoother / slower** catch-up.
	clientSummonVisualFollowTauSec: number,
}

local defaults: SummonFollowerConfig = {
	anchorUpStuds = 4.0,
	anchorBackStuds = 3.1,
	anchorRightStuds = 4.35,
	lookAtUpStuds = 1.35,
	motionBattle = {
		fig8Speed = 3.35,
		fig8Amplitude = 0.15,
	},
	motionAmbient = {
		fig8Speed = 1.25,
		fig8Amplitude = 2.15,
	},
	fig8SecondaryScale = 0.52,
	fig8VerticalScale = 0.42,
	noiseScale = 0.32,
	noiseFreq = 0.38,
	worldVisualTargetFps = 8,
	clientSummonVisualFollowTauSec = 0.32,
}

local SummonFollowerConfig = {}

function SummonFollowerConfig.get(): SummonFollowerConfig
	return defaults
end

return SummonFollowerConfig
