--!strict
--[[
	Dynamic bridge to StarterPlayerScripts.Mocktest modules (dev Rojo only).
	No mocktest behavior here — avoids static require of paths omitted from production.project.json.
]]

local Players = game:GetService("Players")

local MODULE_NAME = "AllyTaggedWorldTargetMocktestClient"

local cachedModule: any = nil

local function getMocktestModule(): any
	if cachedModule ~= nil then
		return cachedModule
	end
	local lp = Players.LocalPlayer
	if not lp then
		return nil
	end
	local ps = lp:FindFirstChild("PlayerScripts")
	if not ps then
		return nil
	end
	local folder = ps:FindFirstChild("Mocktest")
	if not folder then
		return nil
	end
	local modScript = folder:FindFirstChild(MODULE_NAME)
	if not modScript or not modScript:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, modScript)
	if not ok then
		return nil
	end
	cachedModule = result
	return cachedModule
end

local OptionalMocktestClientHooks = {}

function OptionalMocktestClientHooks.tryResolveAllyTaggedWorldUnderMouse(
	screenPos: any,
	battle: { allyUserIdSet: { [number]: boolean } },
	maxDistance: number
): any
	local mod = getMocktestModule()
	if type(mod) ~= "table" then
		return nil
	end
	local fn = (mod :: any).resolveUnderMouse
	if type(fn) ~= "function" then
		return nil
	end
	return fn(screenPos, battle, maxDistance)
end

return OptionalMocktestClientHooks
