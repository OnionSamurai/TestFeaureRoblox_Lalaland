--!strict
--[[
	Maps **`scenario id` → apply(profile)** using modules under **`Scenarios/`**.
]]

local Default = require(script.Parent.Scenarios.Default)
local ZeroSummons = require(script.Parent.Scenarios.ZeroSummons)

local BY_ID: { [string]: (profile: any) -> () } = {
	[Default.id] = Default.apply,
	[ZeroSummons.id] = ZeroSummons.apply,
}

local KNOWN_IDS = table.freeze({
	Default.id,
	ZeroSummons.id,
})

local ScenarioRegistry = {}

ScenarioRegistry.KNOWN_IDS = KNOWN_IDS

function ScenarioRegistry.apply(profile: any, scenarioId: string)
	local fn = BY_ID[scenarioId]
	if fn then
		fn(profile)
		return
	end
	warn(('[MockProfile] Unknown scenario "%s"; using default'):format(scenarioId))
	Default.apply(profile)
end

return ScenarioRegistry
