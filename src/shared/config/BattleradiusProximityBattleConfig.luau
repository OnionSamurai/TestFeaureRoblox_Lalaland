--!strict
--[[
	Production: first eligible player within `activationRadiusStuds` of a live encounter anchor
	(`battleradius` or legacy `battle` tag) wins a deterministic race; server spawns pack, starts
	battle session, and broadcasts `BattleradiusProximityRaceResult` to all clients.

	Anchors with attribute **`MocktestBattleRadius == true`** (G-spawn mock pillars) are skipped —
	use real map anchors or spawn test parts without that attribute.
]]

export type Config = {
	enabled: boolean,
	--- Horizontal distance from encounter anchor to HRP (studs). Smaller than zone `activationDistance` on purpose.
	activationRadiusStuds: number,
	--- How often to evaluate proximity + races (seconds).
	evaluationPeriodSec: number,
}

local BattleradiusProximityBattleConfig: Config = {
	enabled = true,
	--- ~42 studs ≈ one “close” step from a pillar; raise if your anchors are large / offset.
	activationRadiusStuds = 28,
	evaluationPeriodSec = 0.2,
}

return BattleradiusProximityBattleConfig
