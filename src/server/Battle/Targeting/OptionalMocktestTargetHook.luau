--!strict
--[[
	Production-safe loader: if ServerScriptService.Mocktest contains a module that
	implements optional battle target resolution, it is invoked after the main resolver fails.
	No mocktest rules or payload fields live here — only dynamic require by instance name.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local MODULE_NAME = "AllyTaggedWorldTargetMocktestServer"

local cached: any = nil
local tried = false

local function getHook(): any
	if tried then
		return cached
	end
	tried = true
	local folder = ServerScriptService:FindFirstChild("Mocktest")
	if not folder then
		return nil
	end
	local modScript = folder:FindFirstChild(MODULE_NAME)
	if not modScript or not modScript:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, modScript)
	cached = if ok then result else nil
	return cached
end

local OptionalMocktestTargetHook = {}

function OptionalMocktestTargetHook.tryResolve(params: any): any
	local hook = getHook()
	if type(hook) ~= "table" then
		return nil
	end
	local fn = (hook :: any).tryResolveTaggedAllyWorldFromRequest
	if type(fn) ~= "function" then
		return nil
	end
	return fn(params)
end

return OptionalMocktestTargetHook
