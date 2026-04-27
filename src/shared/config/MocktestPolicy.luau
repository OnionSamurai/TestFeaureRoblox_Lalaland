--!strict
--[[
	Central allowlist for mocktest scripts under src/*_mocktest (e.g. totem spawn, ally-tag world pick).
	Production Rojo omits those folders; this still gates behavior if a dev build is published to an unexpected place.
]]

local RunService = game:GetService("RunService")

local MocktestPolicy = {}

-- Roblox place ids where mocktest is allowed (Creator Dashboard → place URL …/places/<id>/…).
local ALLOWED_PLACE_IDS: { [number]: boolean } = {
	[74451223904199] = true,
}

-- Studio: keep mocktest usable when iterating locally even if PlaceId differs.
local ALLOW_IN_STUDIO = true

function MocktestPolicy.enabled(): boolean
	if ALLOWED_PLACE_IDS[game.PlaceId] == true then
		return true
	end
	if ALLOW_IN_STUDIO and RunService:IsStudio() then
		return true
	end
	return false
end

return MocktestPolicy
