--!strict
--[[
	Server-only live admin configuration. Never replicate to clients.
	Add co-operator UserIds for group-owned experiences.
]]

export type ActionCaps = {
	OpenPanel: boolean?,
	ApplyModifier: boolean?,
	SpawnMonster: boolean?,
	SpawnSummon: boolean?,
	SetWorldEvent: boolean?,
}

local LiveAdminConfig = {
	--- Explicit allowlist (required for group-owned places; also used for user-owned overrides).
	ALLOWED_USER_IDS = {3516141855} :: { [number]: ActionCaps },

	--- When true and CreatorType is User, game.CreatorId may use all v1 actions.
	ALLOW_EXPERIENCE_OWNER = true,

	--- Group-owned place: min rank in game.CreatorId group (255 = owner).
	GROUP_MIN_RANK = 255,

	--- Studio play only — local iteration without filling allowlist. Never applies on live servers.
	ALLOW_IN_STUDIO = true,

	DURATION_PRESETS = {
		["15m"] = 15 * 60,
		["30m"] = 30 * 60,
		["1h"] = 3600,
		["2h"] = 7200,
		["24h"] = 86400,
	},

	MAX_DURATION_SEC = 86400,

	APPLY_COOLDOWN_SEC = 0.35,
}

function LiveAdminConfig.presetToSeconds(preset: string): number?
	local sec = LiveAdminConfig.DURATION_PRESETS[preset]
	if type(sec) ~= "number" then
		return nil
	end
	return math.clamp(sec, 1, LiveAdminConfig.MAX_DURATION_SEC)
end

function LiveAdminConfig.durationPresetKeys(): { string }
	return { "15m", "30m", "1h", "2h", "24h" }
end

return LiveAdminConfig
