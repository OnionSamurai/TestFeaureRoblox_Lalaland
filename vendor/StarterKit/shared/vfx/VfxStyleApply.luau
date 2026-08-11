--!strict
--[[
	Applies VfxStyle to particle roots and trail models (family-aware).
	Color / tilt overlay are opt-in: omitted ids leave asset colors alone.
]]

local VfxStyle = require(script.Parent:WaitForChild("VfxStyle"))
local VfxColorProfiles = require(script.Parent:WaitForChild("VfxColorProfiles"))

type VfxStyleT = VfxStyle.VfxStyle

local VfxStyleApply = {}

local function scaleNumberSequence(seq: NumberSequence, mult: number): NumberSequence
	if mult == 1 then
		return seq
	end
	local keypoints = {}
	for _, kp in seq.Keypoints do
		table.insert(
			keypoints,
			NumberSequenceKeypoint.new(kp.Time, kp.Value * mult, kp.Envelope * mult)
		)
	end
	return NumberSequence.new(keypoints)
end

local function scaleNumberRange(range: NumberRange, mult: number): NumberRange
	return NumberRange.new(range.Min * mult, range.Max * mult)
end

local function hasColorOverride(style: VfxStyleT): boolean
	return (typeof(style.colorProfileId) == "string" and style.colorProfileId ~= "")
		or (typeof(style.tiltOverlayProfileId) == "string" and style.tiltOverlayProfileId ~= "")
end

local function solidFromSequence(sequence: ColorSequence): Color3?
	if #sequence.Keypoints > 0 then
		return sequence.Keypoints[1].Value
	end
	return nil
end

function VfxStyleApply.applyColorToParticleRoot(root: Instance, style: VfxStyleT)
	if not hasColorOverride(style) then
		return
	end

	local function applyToEmitter(emitter: ParticleEmitter)
		local composed = VfxColorProfiles.resolveComposed(
			style.colorProfileId,
			style.tiltOverlayProfileId,
			emitter.Color
		)
		if composed then
			emitter.Color = composed
		end
	end

	local function applyToTrail(trail: Trail)
		local composed = VfxColorProfiles.resolveComposed(
			style.colorProfileId,
			style.tiltOverlayProfileId,
			trail.Color
		)
		if composed then
			trail.Color = composed
		end
	end

	if root:IsA("ParticleEmitter") then
		applyToEmitter(root)
	end
	for _, inst in root:GetDescendants() do
		if inst:IsA("ParticleEmitter") then
			applyToEmitter(inst)
		elseif inst:IsA("Trail") then
			applyToTrail(inst)
		elseif inst:IsA("BasePart") and inst.Transparency < 1 then
			-- Tint visible mover meshes only when a replace/tilt solid is available.
			local composed = VfxColorProfiles.resolveComposed(
				style.colorProfileId,
				style.tiltOverlayProfileId,
				ColorSequence.new(inst.Color)
			)
			local solid = if composed then solidFromSequence(composed) else nil
			if solid then
				inst.Color = solid
			end
		end
	end
end

function VfxStyleApply.applyRadiusToParticleRoot(root: Instance, style: VfxStyleT)
	local radius = style.radius
	if typeof(radius) ~= "number" or radius <= 0 then
		return
	end
	-- Particle family: scale emitter Size vs design radius ref (not mesh Pivot scale).
	local mult = radius / VfxStyle.getDesignRadiusRef()
	if math.abs(mult - 1) < 1e-3 then
		return
	end
	local function scaleEmitter(emitter: ParticleEmitter)
		emitter.Size = scaleNumberSequence(emitter.Size, mult)
	end
	if root:IsA("ParticleEmitter") then
		scaleEmitter(root)
	end
	for _, inst in root:GetDescendants() do
		if inst:IsA("ParticleEmitter") then
			scaleEmitter(inst)
		end
	end
end

function VfxStyleApply.applySpeedToParticleRoot(root: Instance, style: VfxStyleT)
	local speed = style.speed
	if typeof(speed) ~= "number" or speed <= 0 or math.abs(speed - 1) < 1e-3 then
		return
	end
	local function scaleEmitter(emitter: ParticleEmitter)
		emitter.Speed = scaleNumberRange(emitter.Speed, speed)
	end
	if root:IsA("ParticleEmitter") then
		scaleEmitter(root)
	end
	for _, inst in root:GetDescendants() do
		if inst:IsA("ParticleEmitter") then
			scaleEmitter(inst)
		end
	end
end

function VfxStyleApply.applyParticleRoot(root: Instance, style: VfxStyleT?)
	if not style then
		return
	end
	VfxStyleApply.applyColorToParticleRoot(root, style)
	VfxStyleApply.applyRadiusToParticleRoot(root, style)
	VfxStyleApply.applySpeedToParticleRoot(root, style)
end

function VfxStyleApply.applyTrailModel(model: Model, style: VfxStyleT?)
	if not style then
		return
	end
	if typeof(style.speed) == "number" and style.speed > 0 then
		model:SetAttribute("Speed", style.speed)
	end
	if typeof(style.radius) == "number" and style.radius > 0 then
		local startR = style.radius
		local existingStart = model:GetAttribute("StartRadius")
		local existingEnd = model:GetAttribute("EndRadius")
		local endR = startR * 0.7
		if typeof(existingStart) == "number" and typeof(existingEnd) == "number" and existingStart > 0 then
			endR = startR * (existingEnd / existingStart)
		end
		model:SetAttribute("StartRadius", startR)
		model:SetAttribute("EndRadius", endR)
	end

	if not hasColorOverride(style) then
		return
	end

	local attrBase = model:GetAttribute("ColorOverTimeSequence") or model:GetAttribute("ColorSequence")
	local baseFallback: ColorSequence? = if typeof(attrBase) == "ColorSequence" then attrBase else nil
	if baseFallback == nil then
		for _, inst in model:GetDescendants() do
			if inst:IsA("Trail") then
				baseFallback = inst.Color
				break
			end
		end
	end

	local sequence = VfxColorProfiles.resolveComposed(
		style.colorProfileId,
		style.tiltOverlayProfileId,
		baseFallback
	)
	if not sequence then
		return
	end

	pcall(function()
		model:SetAttribute("ColorOverTimeSequence", sequence)
		model:SetAttribute("ColorSequence", sequence)
	end)
	for _, inst in model:GetDescendants() do
		if inst:IsA("Trail") then
			inst.Color = sequence
		end
	end
end

function VfxStyleApply.resolveBurstCount(style: VfxStyleT?, assetDefault: number): number
	if style and typeof(style.count) == "number" and style.count >= 1 then
		return math.max(1, math.floor(style.count))
	end
	return math.max(1, math.floor(assetDefault))
end

return VfxStyleApply
