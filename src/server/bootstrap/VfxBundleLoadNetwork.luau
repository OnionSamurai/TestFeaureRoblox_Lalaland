--!strict
--[[
	Server remotes for cloud VFX bundle load (InsertService is server-only).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerRoot = script.Parent.Parent
local VfxBundleLoadService = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("VfxBundleLoadService"))

local ENSURE_NAME = "VfxEnsureBundle"
local INVALIDATE_NAME = "VfxInvalidateBundle"

local VfxBundleLoadNetwork = {}

local function ensureRemote(name: string): RemoteFunction
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	local rf = Instance.new("RemoteFunction")
	rf.Name = name
	rf.Parent = ReplicatedStorage
	return rf
end

function VfxBundleLoadNetwork.start()
	local ensureRemoteFn = ensureRemote(ENSURE_NAME)
	local invalidateRemoteFn = ensureRemote(INVALIDATE_NAME)

	ensureRemoteFn.OnServerInvoke = function(_player: Player, sourcePath: any): { [string]: any }
		if typeof(sourcePath) ~= "string" or sourcePath == "" then
			return { ok = false, state = "Failed", code = "BAD_PATH" }
		end
		local state = VfxBundleLoadService.ensureLoaded(sourcePath)
		return {
			ok = state == "Ready",
			state = state,
		}
	end

	invalidateRemoteFn.OnServerInvoke = function(_player: Player, sourcePath: any): { [string]: any }
		if typeof(sourcePath) ~= "string" or sourcePath == "" then
			return { ok = false, code = "BAD_PATH" }
		end
		VfxBundleLoadService.invalidate(sourcePath)
		return { ok = true }
	end
end

return VfxBundleLoadNetwork
