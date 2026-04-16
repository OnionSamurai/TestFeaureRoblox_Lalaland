--[[
	Profile/DataStore configuration.

	Goals:
	- Reduce accidental live DataStore throttling during Studio iteration.
	- Allow switching between DEV (safe) and PROD (real) without touching code.
]]

local RunService = game:GetService("RunService")

local IS_STUDIO = RunService:IsStudio()

return {
	--- Store name used by ProfileService.GetProfileStore.
	--- In Studio, default to a separate keyspace so you don't spam/dirty production data.
	StoreName = if IS_STUDIO then "PlayerData_DEV" else "PlayerData",

	--- When true (recommended in Studio if you are iterating heavily), use ProfileService's mock mode
	--- (no real DataStore calls). When false, Studio still uses StoreName above (DEV keyspace),
	--- but will hit real DataStore limits.
	UseMockInStudio = false,

	--- Debug guards/logs for detecting accidental double-loads.
	DebugLogLoads = true,
}

