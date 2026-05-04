--!strict

export type ShipConfig = {
	maxSpeed: number,
	maxTotalSpeed: number,
	reverseSpeed: number,
	accelStudsPerSec2: number,
	brakeStudsPerSec2: number,
	lateralDamping: number,
	maxYawRate: number,
	yawRateAccel: number,
	steerAtHighSpeedFactor: number,
	rollPitchDamping: number,
	floatEnabled: boolean,
	floatAmplitude: number,
	floatFrequencyHz: number,
	floatVerticalResponse: number,
	floatMaxVerticalSpeed: number,
	uprightSnapResponse: number,
	maxUpwardBounceSpeed: number,
	maxDownwardSpeed: number,
	reverseSteerAssist: boolean,
	overspeedResponse: number,
}

local Config: ShipConfig = {
	maxSpeed = 65,
	maxTotalSpeed = 90,
	reverseSpeed = 20,
	accelStudsPerSec2 = 42,
	brakeStudsPerSec2 = 60,
	lateralDamping = 7.5,
	maxYawRate = math.rad(70),
	yawRateAccel = math.rad(240),
	steerAtHighSpeedFactor = 0.45,
	rollPitchDamping = 8,
	floatEnabled = true,
	floatAmplitude = 1.4,
	floatFrequencyHz = 0.22,
	floatVerticalResponse = 4.5,
	floatMaxVerticalSpeed = 10,
	uprightSnapResponse = 10,
	maxUpwardBounceSpeed = 12,
	maxDownwardSpeed = 40,
	-- Forward and reverse use opposite steer mapping.
	reverseSteerAssist = true,
	overspeedResponse = 6.5,
}

return Config
