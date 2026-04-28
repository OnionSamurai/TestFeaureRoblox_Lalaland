--[[
	WC3 / Dota-style pseudo-random distribution (PRD) for a repeated Bernoulli trial.

	Use when you want a nominal hit rate (e.g. 50%) with fewer long streaks than
	independent rolls — good for "pick pool A vs pool B" over a short sequence.

	Not the same as guaranteeing exact counts; long-run frequency still trends to `nominalP`.

	Reference: https://liquipedia.net/dota2/Pseudo_Random_Distribution
]]

export type PrdState = {
	--- WC3 constant C for this nominal probability (counter * C capped at 1).
	C: number,
	--- Next trial uses chance min(1, counter * C). Starts at 1.
	counter: number,
}

-- Dota/WC3 C for a subset of nominal P (same table as common wiki extracts).
local C_BY_P: { [number]: number } = {
	[0.5] = 0.30210,
}

local function nominalToC(nominalP: number): number
	local p = math.clamp(nominalP, 0, 1)
	if p <= 0 then
		return 0
	end
	if p >= 1 then
		return 1
	end
	if math.abs(p - 0.5) < 1e-9 then
		return C_BY_P[0.5]
	end
	-- Rough fallback when no table entry: scale from p=0.5 anchor (good enough for tuning).
	return C_BY_P[0.5] * (p / 0.5)
end

local function new(nominalP: number): PrdState
	return {
		C = nominalToC(nominalP),
		counter = 1,
	}
end

--- One PRD trial. On hit, resets counter for the next sequence; on miss, increases counter.
local function roll(state: PrdState): boolean
	local chance = math.min(1, state.counter * state.C)
	local hit = math.random() < chance
	if hit then
		state.counter = 1
	else
		state.counter += 1
	end
	return hit
end

return {
	new = new,
	roll = roll,
}
