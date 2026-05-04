--[[
	Profile/DataStore configuration (production-shaped save path).

	**Mock profile tests:** `Server/config/MockProfile/` (**`UseMockDataService`**, **`MockProfileScenarioId`**,
	scenario modules under **`Scenarios/`**) — canonical path; do not add Studio-only wipes here.
]]

local RunService = game:GetService("RunService")

local IS_STUDIO = RunService:IsStudio()

return {
	--- Store name used by ProfileService.GetProfileStore.
	--- In Studio, default to separate key **`PlayerData_DEV`** when **`UseMockDataService`** is false.
	StoreName = if IS_STUDIO then "PlayerData_DEV" else "PlayerData",

	--- Debug guards/logs for detecting accidental double-loads.
	DebugLogLoads = true,
}
