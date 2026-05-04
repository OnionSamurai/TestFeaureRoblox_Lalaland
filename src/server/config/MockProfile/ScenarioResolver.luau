--!strict
--[[
	Single source of scenario id: **`Config.MockProfileScenarioId`** (trimmed). Empty / invalid type → **`default`**.
	Registry rejects unknown ids with a warning and applies **`default`**. Prefer editing **`MockProfile/Config.luau`** over ad-hoc Studio-only overrides to avoid typo drift.
]]

export type MockProfileConfigForResolve = {
	MockProfileScenarioId: string?,
}

local function trimScenarioId(raw: any): string
	if typeof(raw) ~= "string" then
		return ""
	end
	local s = raw :: string
	s = select(1, s:gsub("^%s+", ""))
	s = select(1, s:gsub("%s+$", ""))
	return s
end

local ScenarioResolver = {}

function ScenarioResolver.resolve(config: MockProfileConfigForResolve): string
	local trimmed = trimScenarioId(config.MockProfileScenarioId)
	if trimmed ~= "" then
		return trimmed
	end
	return "default"
end

return ScenarioResolver
