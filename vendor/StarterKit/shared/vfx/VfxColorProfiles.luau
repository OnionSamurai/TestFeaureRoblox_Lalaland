--!strict
--[[
	Named color profiles for Feature FX (kit-owned).
	Skills send colorProfileId / tiltOverlayProfileId; engine resolves here.

	Opt-in only: omit those ids → asset colors stay untouched.
	tiltOverlay is a second layer (hue tilt + optional tint), not Trail ColorOverTime.
]]

export type ColorProfileKind = "solid" | "overTime" | "rainbowOffset" | "tiltOverlay"

export type ColorProfile = {
	kind: ColorProfileKind,
	color: Color3?,
	sequence: ColorSequence?,
	--- rainbowOffset: how many hue turns across the sequence (default 1).
	cycles: number?,
	--- rainbowOffset: starting hue 0..1 (default 0).
	offset: number?,
	--- tiltOverlay: blend toward `color` (0..1, default 0.35).
	strength: number?,
	--- tiltOverlay: additive hue shift 0..1 (wraps).
	hueTilt: number?,
}

local VfxColorProfiles = {}

local PROFILES: { [string]: ColorProfile } = {
	-- Heal family
	heal_green = {
		kind = "solid",
		color = Color3.fromRGB(100, 255, 150),
	},
	heal_soft = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(180, 255, 210)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 160)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 200, 120)),
		}),
	},
	heal_gold = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 190, 80)),
		}),
	},

	-- Element / status looks
	fire_orange = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 120, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 30, 20)),
		}),
	},
	ice_cyan = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(230, 250, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 210, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 140, 220)),
		}),
	},
	lightning_yellow = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 240, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 180, 255)),
		}),
	},
	poison_purple = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 255, 120)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(140, 60, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 20, 80)),
		}),
	},
	void_magenta = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 220)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 40, 180)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 0, 40)),
		}),
	},
	holy_white = {
		kind = "overTime",
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 245, 200)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 220, 255)),
		}),
	},
	blood_red = {
		kind = "solid",
		color = Color3.fromRGB(200, 30, 40),
	},
	steel_gray = {
		kind = "solid",
		color = Color3.fromRGB(180, 190, 200),
	},

	-- Rainbow family
	rainbow = {
		kind = "rainbowOffset",
		cycles = 1,
		offset = 0,
	},
	rainbow_fast = {
		kind = "rainbowOffset",
		cycles = 2,
		offset = 0,
	},
	rainbow_offset_third = {
		kind = "rainbowOffset",
		cycles = 1,
		offset = 0.33,
	},

	-- Tilt overlays (second layer — apply on top of base / asset color)
	tilt_warm = {
		kind = "tiltOverlay",
		color = Color3.fromRGB(255, 160, 80),
		strength = 0.4,
		hueTilt = 0.04,
	},
	tilt_cool = {
		kind = "tiltOverlay",
		color = Color3.fromRGB(120, 180, 255),
		strength = 0.4,
		hueTilt = -0.06,
	},
	tilt_gold = {
		kind = "tiltOverlay",
		color = Color3.fromRGB(255, 210, 90),
		strength = 0.45,
		hueTilt = 0.08,
	},
	tilt_toxic = {
		kind = "tiltOverlay",
		color = Color3.fromRGB(140, 255, 60),
		strength = 0.4,
		hueTilt = 0.2,
	},
	tilt_shadow = {
		kind = "tiltOverlay",
		color = Color3.fromRGB(40, 20, 60),
		strength = 0.5,
		hueTilt = -0.1,
	},
	tilt_hue_plus = {
		kind = "tiltOverlay",
		strength = 0,
		hueTilt = 0.15,
	},
	tilt_hue_minus = {
		kind = "tiltOverlay",
		strength = 0,
		hueTilt = -0.15,
	},
}

local function wrap01(n: number): number
	return n - math.floor(n)
end

local function buildRainbowSequence(cycles: number, offset: number): ColorSequence
	local turns = math.max(0.25, cycles)
	local keypoints = {}
	local steps = 6
	for i = 0, steps do
		local t = i / steps
		local hue = wrap01(offset + t * turns)
		table.insert(keypoints, ColorSequenceKeypoint.new(t, Color3.fromHSV(hue, 0.85, 1)))
	end
	return ColorSequence.new(keypoints)
end

local function tiltColor(base: Color3, overlay: ColorProfile): Color3
	local h, s, v = base:ToHSV()
	local hueTilt = overlay.hueTilt or 0
	if hueTilt ~= 0 then
		h = wrap01(h + hueTilt)
	end
	local tilted = Color3.fromHSV(h, s, v)
	local tint = overlay.color
	local strength = overlay.strength or 0
	if tint and strength > 0 then
		return tilted:Lerp(tint, math.clamp(strength, 0, 1))
	end
	return tilted
end

function VfxColorProfiles.get(profileId: string): ColorProfile?
	return PROFILES[profileId]
end

function VfxColorProfiles.listIds(): { string }
	local ids = {}
	for id in PROFILES do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

function VfxColorProfiles.listIdsByKind(kind: ColorProfileKind): { string }
	local ids = {}
	for id, profile in PROFILES do
		if profile.kind == kind then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

--- Resolve replace-color profiles only (solid / overTime / rainbowOffset).
function VfxColorProfiles.resolveSequence(profileId: string): ColorSequence?
	local profile = PROFILES[profileId]
	if not profile then
		return nil
	end
	if profile.kind == "tiltOverlay" then
		return nil
	end
	if profile.kind == "solid" and profile.color then
		return ColorSequence.new(profile.color)
	end
	if profile.kind == "overTime" and profile.sequence then
		return profile.sequence
	end
	if profile.kind == "rainbowOffset" then
		return buildRainbowSequence(profile.cycles or 1, profile.offset or 0)
	end
	return nil
end

function VfxColorProfiles.resolveSolid(profileId: string): Color3?
	local profile = PROFILES[profileId]
	if not profile then
		return nil
	end
	if profile.kind == "tiltOverlay" then
		return profile.color
	end
	if profile.kind == "solid" and profile.color then
		return profile.color
	end
	local seq = VfxColorProfiles.resolveSequence(profileId)
	if seq and #seq.Keypoints > 0 then
		return seq.Keypoints[1].Value
	end
	return nil
end

--- Apply a tiltOverlay profile onto an existing ColorSequence (asset or base profile).
function VfxColorProfiles.applyTiltOverlay(base: ColorSequence, overlayProfileId: string): ColorSequence?
	local overlay = PROFILES[overlayProfileId]
	if not overlay or overlay.kind ~= "tiltOverlay" then
		return nil
	end
	local keypoints = {}
	for _, kp in base.Keypoints do
		table.insert(keypoints, ColorSequenceKeypoint.new(kp.Time, tiltColor(kp.Value, overlay)))
	end
	return ColorSequence.new(keypoints)
end

--- Compose: optional replace profile, then optional tilt overlay.
--- Returns nil when neither id is set (caller must leave asset color alone).
function VfxColorProfiles.resolveComposed(colorProfileId: string?, tiltOverlayProfileId: string?, baseFallback: ColorSequence?): ColorSequence?
	local sequence: ColorSequence? = nil
	if typeof(colorProfileId) == "string" and colorProfileId ~= "" then
		sequence = VfxColorProfiles.resolveSequence(colorProfileId)
		if not sequence then
			warn("[VfxColorProfiles] Unknown colorProfileId:", colorProfileId)
		end
	end
	if sequence == nil then
		sequence = baseFallback
	end
	if typeof(tiltOverlayProfileId) == "string" and tiltOverlayProfileId ~= "" then
		if sequence == nil then
			warn("[VfxColorProfiles] tiltOverlayProfileId set but no base ColorSequence:", tiltOverlayProfileId)
			return nil
		end
		local tilted = VfxColorProfiles.applyTiltOverlay(sequence, tiltOverlayProfileId)
		if not tilted then
			warn("[VfxColorProfiles] Unknown or non-tilt tiltOverlayProfileId:", tiltOverlayProfileId)
			return sequence
		end
		return tilted
	end
	return sequence
end

return VfxColorProfiles
