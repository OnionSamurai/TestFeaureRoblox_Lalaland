--!strict
--[[
	Tweak companion summon default anchor (character-relative, studs from HumanoidRootPart).
	Used by `SummonFollowerLayout.computeIdealCFrame` (server SummonWorldVisuals).

	Axes (standing character): **up** = HRP UpVector, **back** = behind the character (-LookVector),
	**right** = HRP RightVector. Base position = HRP.Position + up*upStuds + (-look)*backStuds + right*rightStuds
	(then figure-8 in right/back plus optional up-layer wiggle, then noise).
]]

--- Figure-8 tuning for the **world companion** anchor (same in and out of battle — avoids orbit snap at session boundaries).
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
	--- Figure-8 for `SummonWorldVisuals` companion (battle + overworld share one curve for continuity).
	motion: SummonFollowMotionPreset,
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
	--- **Client only** switch transition: outgoing summon fades to invisible over this duration.
	clientSummonSwitchFadeOutSec: number,
	--- **Client only** switch transition: delay before the new summon starts fading in.
	clientSummonSwitchFadeInDelaySec: number,
	--- **Client only** switch transition: new summon fade-in duration to fully visible.
	clientSummonSwitchFadeInSec: number,
	--- **Client only** when the outgoing summon is **dead** (auto-promote switch): studs to sink downward in world space while fading out.
	clientSummonDeathSinkStuds: number,
	--- **Client only** death-outgoing summon fade duration (often longer than a manual bench switch).
	clientSummonDeathFadeSec: number,
	--- **Client only**: time constant (seconds) to ease **`Transparency`** toward dead tint (≈0.85) / back to 0 instead of snapping.
	clientSummonHpDeadTintTweenSec: number,
	--- **Client only** (`SummonSwitchOrbVfx` + `HandApp`): after summon-switch burst starts, hold **solo card draw intros** roughly this long so redraws read after orb VFX.
	clientSummonSwitchBurstHandHoldSec: number,
}

local defaults: SummonFollowerConfig = {
	anchorUpStuds = 4.0,
	anchorBackStuds = 3.1,
	anchorRightStuds = 4.35,
	lookAtUpStuds = 1.35,
	motion = {
		fig8Speed = 1.25,
		fig8Amplitude = 2.15,
	},
	fig8SecondaryScale = 0.52,
	fig8VerticalScale = 0.42,
	noiseScale = 0.32,
	noiseFreq = 0.38,
	worldVisualTargetFps = 12,
	clientSummonVisualFollowTauSec = 0.18,
	clientSummonSwitchFadeOutSec = 0.14,
	clientSummonSwitchFadeInDelaySec = 0.12,
	clientSummonSwitchFadeInSec = 0.16,
	clientSummonDeathSinkStuds = 3.25,
	clientSummonDeathFadeSec = 0.55,
	clientSummonHpDeadTintTweenSec = 0.45,
	clientSummonSwitchBurstHandHoldSec = 0.55,
}

local SummonFollowerConfig = {}

function SummonFollowerConfig.get(): SummonFollowerConfig
	return defaults
end

return SummonFollowerConfig
