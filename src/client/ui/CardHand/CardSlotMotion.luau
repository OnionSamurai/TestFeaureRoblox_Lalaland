--[[
	CardHand draw / sort motion (Flipper): travel into slot, rotation jiggle, jelly scale on deal;
	sort slides reset pose without jelly.

	Used by HandCard only; lives with the CardHand UI group.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Flipper = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("flipper"))

--- Spring presets in `defaultTuning()` are tuned for this total jelly + wiggle duration (approx).
local JELLY_REFERENCE_DURATION_SECONDS = 0.8

--- Shorter duration → higher frequency multiplier → faster jelly + rotation wiggle.
local function jellyFrequencyMultiplier(durationSeconds: number?): number
	if durationSeconds == nil then
		return 1
	end
	local d = math.clamp(durationSeconds, 0.08, 4)
	return JELLY_REFERENCE_DURATION_SECONDS / d
end

export type Tuning = {
	--- When travel = 1, card is this far left/up from rest (pixels).
	travelMaxOffsetX: number,
	travelMaxOffsetY: number,
	travelFrequency: number,
	travelDamping: number,
	--- Sort / slide along X only (pixels); spring to 0.
	sortSlideFrequency: number,
	sortSlideDamping: number,
	--- Travel is 1→0; when value <= this, jelly/impact starts (overlaps last bit of travel; avoids waiting onComplete tail).
	impactTravelThreshold: number,
	--- Extra rotation (deg) at impact, then springs to 0.
	jiggleRotationDeg: number,
	jiggleOvershootFrequency: number,
	jiggleOvershootDamping: number,
	jiggleSettleFrequency: number,
	jiggleSettleDamping: number,
	--- Scale 1 = rest; peak > 1 = squash bounce.
	scaleBouncePeak: number,
	scalePopFrequency: number,
	scalePopDamping: number,
	scaleSettleFrequency: number,
	scaleSettleDamping: number,
	--- Draw-only “jelly” land: scale peaks above 1, dips below, then settles (sort skips this).
	jellyStretchPeak: number,
	jellySquashTrough: number,
	jellyStretchFrequency: number,
	jellyStretchDamping: number,
	jellySquashFrequency: number,
	jellySquashDamping: number,
	jellySettleFrequency: number,
	jellySettleDamping: number,
}

local function defaultTuning(): Tuning
	return {
		travelMaxOffsetX = 300,
		travelMaxOffsetY = 18,
		travelFrequency = 4.2,
		travelDamping = 0.88,
		impactTravelThreshold = 0.17,
		sortSlideFrequency = 8,
		sortSlideDamping = 0.9,
		jiggleRotationDeg = 5.5,
		jiggleOvershootFrequency = 16,
		jiggleOvershootDamping = 0.42,
		jiggleSettleFrequency = 10,
		jiggleSettleDamping = 0.88,
		scaleBouncePeak = 1.07,
		scalePopFrequency = 14,
		scalePopDamping = 0.48,
		scaleSettleFrequency = 9,
		scaleSettleDamping = 0.78,
		jellyStretchPeak = 1.11,
		jellySquashTrough = 0.965,
		jellyStretchFrequency = 11,
		jellyStretchDamping = 0.38,
		jellySquashFrequency = 8.5,
		jellySquashDamping = 0.52,
		jellySettleFrequency = 7.5,
		jellySettleDamping = 0.82,
	}
end

local DEFAULT: Tuning = defaultTuning()

local function resolveTuning(overrides: Tuning?): Tuning
	if not overrides then
		return DEFAULT
	end
	local o = overrides
	return {
		travelMaxOffsetX = o.travelMaxOffsetX,
		travelMaxOffsetY = o.travelMaxOffsetY,
		travelFrequency = o.travelFrequency,
		travelDamping = o.travelDamping,
		impactTravelThreshold = o.impactTravelThreshold,
		sortSlideFrequency = o.sortSlideFrequency,
		sortSlideDamping = o.sortSlideDamping,
		jiggleRotationDeg = o.jiggleRotationDeg,
		jiggleOvershootFrequency = o.jiggleOvershootFrequency,
		jiggleOvershootDamping = o.jiggleOvershootDamping,
		jiggleSettleFrequency = o.jiggleSettleFrequency,
		jiggleSettleDamping = o.jiggleSettleDamping,
		scaleBouncePeak = o.scaleBouncePeak,
		scalePopFrequency = o.scalePopFrequency,
		scalePopDamping = o.scalePopDamping,
		scaleSettleFrequency = o.scaleSettleFrequency,
		scaleSettleDamping = o.scaleSettleDamping,
		jellyStretchPeak = o.jellyStretchPeak,
		jellySquashTrough = o.jellySquashTrough,
		jellyStretchFrequency = o.jellyStretchFrequency,
		jellyStretchDamping = o.jellyStretchDamping,
		jellySquashFrequency = o.jellySquashFrequency,
		jellySquashDamping = o.jellySquashDamping,
		jellySettleFrequency = o.jellySettleFrequency,
		jellySettleDamping = o.jellySettleDamping,
	}
end

--- Shallow-merge keys onto a copy of defaults (hand UI can pass DRAW_OFFSET_* fields only).
local function mergeDefaults(partial: { [string]: any }?): Tuning
	local t = defaultTuning()
	if partial then
		for k, v in partial do
			(t :: any)[k] = v
		end
	end
	return t
end

--- Lighter land for hand resort / slide (smaller jiggle & scale).
local function sortTuning(): Tuning
	local t = defaultTuning()
	t.jiggleRotationDeg = 2.2
	t.scaleBouncePeak = 1.03
	t.jiggleOvershootFrequency = 18
	t.jiggleOvershootDamping = 0.5
	return t
end

local function disconnectSafe(conn: any)
	if conn ~= nil and typeof(conn.disconnect) == "function" then
		conn:disconnect()
	end
end

--- Draw land only: stretch → squash → settle to 1 (jelly-like, all Flipper springs).
local function playJellyScaleLand(scaleMotor: any, tun: Tuning, impactStrength: number, freqMul: number)
	local s = math.clamp(impactStrength, 0, 2)
	local m = math.max(freqMul, 0.05)
	local stretch = 1 + (tun.jellyStretchPeak - 1) * s
	local squash = 1 - (1 - tun.jellySquashTrough) * s

	local connStretch: any
	connStretch = scaleMotor:onComplete(function()
		disconnectSafe(connStretch)
		local connSquash: any
		connSquash = scaleMotor:onComplete(function()
			disconnectSafe(connSquash)
			scaleMotor:setGoal(
				Flipper.Spring.new(1, {
					frequency = tun.jellySettleFrequency * m,
					dampingRatio = tun.jellySettleDamping,
				})
			)
		end)
		scaleMotor:setGoal(
			Flipper.Spring.new(squash, {
				frequency = tun.jellySquashFrequency * m,
				dampingRatio = tun.jellySquashDamping,
			})
		)
	end)
	scaleMotor:setGoal(
		Flipper.Spring.new(stretch, {
			frequency = tun.jellyStretchFrequency * m,
			dampingRatio = tun.jellyStretchDamping,
		})
	)
end

--- Newly dealt cards: rotation wiggle + jelly scale.
local function chainDrawImpact(
	jiggleMotor: any,
	scaleMotor: any,
	t: Tuning,
	impactStrength: number,
	jiggleSign: number,
	freqMul: number
)
	local s = math.clamp(impactStrength, 0, 2)
	local m = math.max(freqMul, 0.05)
	local jPeak = t.jiggleRotationDeg * jiggleSign * s
	local connJ: any
	connJ = jiggleMotor:onComplete(function()
		disconnectSafe(connJ)
		jiggleMotor:setGoal(
			Flipper.Spring.new(0, {
				frequency = t.jiggleSettleFrequency * m,
				dampingRatio = t.jiggleSettleDamping,
			})
		)
	end)
	jiggleMotor:setGoal(
		Flipper.Spring.new(jPeak, {
			frequency = t.jiggleOvershootFrequency * m,
			dampingRatio = t.jiggleOvershootDamping,
		})
	)

	playJellyScaleLand(scaleMotor, t, s, m)
end

export type DrawIntoSlotParams = {
	travelMotor: Flipper.SingleMotor,
	jiggleMotor: Flipper.SingleMotor,
	scaleMotor: Flipper.SingleMotor,
	tuning: Tuning?,
	--- Called right before travel spring (defer visibility here).
	onCardShown: (() -> ())?,
	--- 1 = full juice; use ~0.35 for subtle sort-style land on a draw if needed.
	impactStrength: number?,
	--- +1 or -1 for jiggle direction variety.
	jiggleSign: number?,
	--- Target time (seconds) for jelly scale + impact rotation wiggle to finish; shorter = faster.
	--- Omit for built-in reference duration (~0.5s at multiplier 1).
	jellyDurationSeconds: number?,
}

--- Travel along normalized 1 → 0 (1 = off to the “deck” side, 0 = home). Then impact.
local function playDrawIntoSlot(params: DrawIntoSlotParams)
	local t = resolveTuning(params.tuning)
	local js = params.jiggleSign or 1
	local sign = if js < 0 then -1 else 1
	local strength = if params.impactStrength == nil then 1 else params.impactStrength
	local jellyFreqMul = jellyFrequencyMultiplier(params.jellyDurationSeconds)

	-- Instant(1) completes same frame; defer spring + onComplete so travel actually starts at 1.
	params.travelMotor:setGoal(Flipper.Instant.new(1))
	task.delay(0, function()
		if params.onCardShown then
			params.onCardShown()
		end

		local impactFired = false
		local thresh = math.clamp(t.impactTravelThreshold, 0.02, 0.55)

		local function fireImpactOnce()
			if impactFired then
				return
			end
			impactFired = true
			chainDrawImpact(params.jiggleMotor, params.scaleMotor, t, strength, sign, jellyFreqMul)
		end

		local stepConn: any
		stepConn = params.travelMotor:onStep(function(value: number)
			if value <= thresh then
				disconnectSafe(stepConn)
				stepConn = nil
				fireImpactOnce()
			end
		end)

		local conn: any
		conn = params.travelMotor:onComplete(function()
			disconnectSafe(conn)
			disconnectSafe(stepConn)
			stepConn = nil
			-- Fallback if step never crossed (e.g. unusually fast tick)
			if not impactFired then
				fireImpactOnce()
			end
		end)
		params.travelMotor:setGoal(
			Flipper.Spring.new(0, {
				frequency = t.travelFrequency,
				dampingRatio = t.travelDamping,
			})
		)
	end)
end

export type SortSlideParams = {
	slidePixelMotor: Flipper.SingleMotor,
	startPixels: number,
	jiggleMotor: Flipper.SingleMotor,
	scaleMotor: Flipper.SingleMotor,
	tuning: Tuning?,
}

--- Horizontal slide in pixels only; no jelly / impact (reserved for draws).
local function playSortSlideIntoSlot(params: SortSlideParams)
	local t = resolveTuning(params.tuning)

	params.slidePixelMotor:setGoal(Flipper.Instant.new(params.startPixels))
	task.delay(0, function()
		local conn: any
		conn = params.slidePixelMotor:onComplete(function()
			disconnectSafe(conn)
			params.jiggleMotor:setGoal(Flipper.Instant.new(0))
			params.scaleMotor:setGoal(Flipper.Instant.new(1))
		end)
		params.slidePixelMotor:setGoal(
			Flipper.Spring.new(0, {
				frequency = t.sortSlideFrequency,
				dampingRatio = t.sortSlideDamping,
			})
		)
	end)
end

return {
	DEFAULT_TUNING = DEFAULT,
	defaultTuning = defaultTuning,
	sortTuning = sortTuning,
	resolveTuning = resolveTuning,
	mergeDefaults = mergeDefaults,
	--- Duration the default jelly springs were tuned for; `jellyDurationSeconds` is relative to this.
	JELLY_REFERENCE_DURATION_SECONDS = JELLY_REFERENCE_DURATION_SECONDS,
	playDrawIntoSlot = playDrawIntoSlot,
	playSortSlideIntoSlot = playSortSlideIntoSlot,
}
