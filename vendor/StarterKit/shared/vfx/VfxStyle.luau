--!strict
--[[
	Family-aware FX style knobs (payload). See Feature-FX-Reuse-Split style matrix.
	radius = stage/emission size · speed = playback rate · count = whole-system burst spawns
	colorProfileId = named replace color (opt-in)
	tiltOverlayProfileId = named hue/tint overlay on top of base or asset color (opt-in)
]]

export type VfxStyle = {
	colorProfileId: string?,
	--- Second layer: hue tilt + optional tint over base/asset color. Not trail ColorOverTime.
	tiltOverlayProfileId: string?,
	--- Stage / emission size (orbit radius; particle size scale vs design ref).
	radius: number?,
	--- Playback / motion multiplier (1 = default).
	speed: number?,
	--- Burst spawn count for the whole particle system or part/model unit.
	count: number?,
}

local VfxStyle = {}

local DESIGN_RADIUS_REF = 10

function VfxStyle.getDesignRadiusRef(): number
	return DESIGN_RADIUS_REF
end

function VfxStyle.normalize(raw: any): VfxStyle?
	if typeof(raw) ~= "table" then
		return nil
	end
	local style: VfxStyle = {}
	if typeof(raw.colorProfileId) == "string" and raw.colorProfileId ~= "" then
		style.colorProfileId = raw.colorProfileId
	end
	if typeof(raw.tiltOverlayProfileId) == "string" and raw.tiltOverlayProfileId ~= "" then
		style.tiltOverlayProfileId = raw.tiltOverlayProfileId
	end
	if typeof(raw.radius) == "number" and raw.radius > 0 then
		style.radius = raw.radius
	end
	if typeof(raw.speed) == "number" and raw.speed > 0 then
		style.speed = raw.speed
	end
	local count = raw.count
	if typeof(count) ~= "number" then
		count = raw.spawnCount
	end
	if typeof(count) == "number" and count >= 1 then
		style.count = math.max(1, math.floor(count))
	end
	if
		style.colorProfileId == nil
		and style.tiltOverlayProfileId == nil
		and style.radius == nil
		and style.speed == nil
		and style.count == nil
	then
		return nil
	end
	return style
end

return VfxStyle
