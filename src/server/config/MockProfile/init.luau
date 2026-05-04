--!strict
--[[
	**MockProfile** hub — **`Config`**, **`applyAfterReconcile`**, **`SCENARIO_IDS`**.

	Team convention: scripted profile shapes for tests live here (**`UseMockDataService`** + **`MockProfileScenarioId`**);
	transient keyed mocktests stay under **`*_mocktest`**. Scenario selection is **config-only** (**`MockProfile/Config.luau`**).
]]

local ConfigModule = require(script.Config)
local ScenarioResolver = require(script.ScenarioResolver)
local ScenarioRegistry = require(script.ScenarioRegistry)

local MockProfile = {}

MockProfile.Config = ConfigModule

MockProfile.SCENARIO_IDS = ScenarioRegistry.KNOWN_IDS

function MockProfile.applyAfterReconcile(profile: any)
	local scenarioId = ScenarioResolver.resolve(MockProfile.Config)
	ScenarioRegistry.apply(profile, scenarioId)
end

return MockProfile
