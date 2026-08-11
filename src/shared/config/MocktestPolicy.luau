--!strict
--[[
	Central policy for mocktest scripts under `src/*_mocktest` (and optional prod bridges).

	**Global gate:** `enabled()` — **`RunService:IsStudio()`** (edit/play in Roblox Studio) **or**
	allowed dev **place id** (see below). Call `MocktestPolicy.isStudio()` when you only need the Studio check.

	**Per-feature gate:** `featureEnabled(key)` — fast test loop: turn one mocktest off without
	removing scripts from the project.

	**Studio / live dev:** add a **boolean** (or number) attribute on **Workspace**:
	  Name: `Mocktest_<FeatureKey>`   e.g. `Mocktest_SummonSwitch`
	  Value: `false` or `0` = off; `true`, `1`, or *missing* = on (when global `enabled()` is true).
	  String `"off"` / `"false"` / `"0"` is also treated as off.

	Keys: use `MocktestPolicy.Features.*` (frozen table below) so attribute names stay consistent.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MocktestPolicy = {}

-- Roblox place ids where mocktest is allowed (Creator Dashboard → place URL …/places/<id>/…).
local ALLOWED_PLACE_IDS: { [number]: boolean } = {
	[74451223904199] = true,
}

local ATTR_PREFIX = "Mocktest_"

--- Attribute suffix = value (Workspace attribute `Mocktest_<value>`).
MocktestPolicy.Features = table.freeze({
	SummonSwitchDebugClient = "SummonSwitchDebugClient",
	SummonHighlightHover = "SummonHighlightHover",
	BattleRadiusSpawn = "BattleRadiusSpawn",
	DamageNumberKeys = "DamageNumberKeys",
	SummonMockPickup = "SummonMockPickup",
	ActiveSummonKillSwitch = "ActiveSummonKillSwitch",
	CardHandUiPreview = "CardHandUiPreview",
	BattleModeHarness = "BattleModeHarness",
	VfxCloudHarness = "VfxCloudHarness",
})

--- True while running inside Roblox Studio (local `.rbxl` edit or Start). Use this when wiring
--- Studio-only dev behavior next to mocktests.
function MocktestPolicy.isStudio(): boolean
	return RunService:IsStudio()
end

function MocktestPolicy.enabled(): boolean
	if MocktestPolicy.isStudio() then
		return true
	end
	return ALLOWED_PLACE_IDS[game.PlaceId] == true
end

--- When `enabled()` is false, always false. When true (Studio or dev place): default **on** unless Workspace has
--- `Mocktest_<featureKey>` explicitly off.
function MocktestPolicy.featureEnabled(featureKey: string): boolean
	if not MocktestPolicy.enabled() then
		return false
	end
	if featureKey == "" then
		return false
	end
	local v = Workspace:GetAttribute(ATTR_PREFIX .. featureKey)
	if v == false or v == 0 then
		return false
	end
	if typeof(v) == "string" then
		local s = string.lower((v :: string))
		if s == "off" or s == "false" or s == "0" then
			return false
		end
	end
	return true
end

return MocktestPolicy
