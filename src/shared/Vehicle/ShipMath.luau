--!strict

local ShipMath = {}

function ShipMath.throttleCurve(rawThrottle: number): number
	local t = math.clamp(rawThrottle, -1, 1)
	if t >= 0 then
		return t ^ 1.4
	end
	return -((-t) ^ 1.2)
end

function ShipMath.steerCurve(rawSteer: number): number
	local s = math.clamp(rawSteer, -1, 1)
	return s * 0.7 + (s ^ 3) * 0.3
end

function ShipMath.speedSteerFactor(speedRatio: number, atHighSpeedFactor: number): number
	local ratio = math.clamp(speedRatio, 0, 1)
	return 1 + (atHighSpeedFactor - 1) * ratio
end

return ShipMath
