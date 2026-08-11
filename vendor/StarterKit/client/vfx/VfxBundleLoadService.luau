--!strict
--[[
	Client bridge — requests server InsertService load; orchestrators read ReplicatedStorage paths.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VfxCloudBundleRegistry =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("VfxCloudBundleRegistry"))
local VfxSourceResolver = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSourceResolver")
)

type LoadState = "Queued" | "Loading" | "Ready" | "Failed"

local ENSURE_NAME = "VfxEnsureBundle"
local INVALIDATE_NAME = "VfxInvalidateBundle"
local LOG_PREFIX = "[VfxBundleLoadService:Client]"

local records: { [string]: LoadState } = {}
local started = false

local VfxBundleLoadService = {}

local function getRemote(name: string): RemoteFunction?
	local remote = ReplicatedStorage:FindFirstChild(name)
	if remote and remote:IsA("RemoteFunction") then
		return remote
	end
	return nil
end

local function setState(sourcePath: string, state: LoadState)
	records[sourcePath] = state
end

function VfxBundleLoadService.getState(sourcePath: string): LoadState
	return records[sourcePath] or "Queued"
end

function VfxBundleLoadService.isReady(sourcePath: string): boolean
	if VfxBundleLoadService.getState(sourcePath) == "Ready" then
		return VfxSourceResolver.resolveReplicatedStoragePath(sourcePath) ~= nil
	end
	return false
end

function VfxBundleLoadService.ensureLoaded(sourcePath: string, onReady: (() -> ())?): ()
	local mapping = VfxCloudBundleRegistry.getMapping(sourcePath)
	if not VfxCloudBundleRegistry.useCloudBundles or not mapping then
		if VfxSourceResolver.resolveReplicatedStoragePath(sourcePath) then
			setState(sourcePath, "Ready")
		end
		if onReady then
			onReady()
		end
		return
	end

	if VfxBundleLoadService.isReady(sourcePath) then
		if onReady then
			onReady()
		end
		return
	end

	local function finish(state: LoadState)
		setState(sourcePath, state)
		if onReady then
			onReady()
		end
	end

	setState(sourcePath, "Loading")
	task.spawn(function()
		local remote = getRemote(ENSURE_NAME)
		if not remote then
			warn(LOG_PREFIX, ENSURE_NAME, "missing — is server running?")
			local rsRoot = VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
			finish(if rsRoot then "Ready" else "Failed")
			return
		end

		local ok, result = pcall(function()
			return remote:InvokeServer(sourcePath)
		end)
		if not ok or type(result) ~= "table" then
			warn(LOG_PREFIX, "InvokeServer failed:", result)
			local rsRoot = VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
			finish(if rsRoot then "Ready" else "Failed")
			return
		end

		local state = if typeof(result.state) == "string" then result.state else "Failed"
		if state == "Ready" and not VfxSourceResolver.resolveReplicatedStoragePath(sourcePath) then
			state = "Failed"
		end
		finish(state :: LoadState)
	end)
end

function VfxBundleLoadService.preloadCore()
	for _, sourcePath in VfxCloudBundleRegistry.getCorePreloadSourcePaths() do
		VfxBundleLoadService.ensureLoaded(sourcePath)
	end
end

function VfxBundleLoadService.invalidate(sourcePath: string)
	records[sourcePath] = "Queued"
	local remote = getRemote(INVALIDATE_NAME)
	if remote then
		pcall(function()
			remote:InvokeServer(sourcePath)
		end)
	end
end

function VfxBundleLoadService.reload(sourcePath: string, onReady: (() -> ())?)
	VfxBundleLoadService.invalidate(sourcePath)
	VfxBundleLoadService.ensureLoaded(sourcePath, onReady)
end

function VfxBundleLoadService.getStatusLine(sourcePath: string): string
	local mapping = VfxCloudBundleRegistry.getMapping(sourcePath)
	if not mapping then
		return ("%s: (no cloud mapping)"):format(sourcePath)
	end
	local state = VfxBundleLoadService.getState(sourcePath)
	local parts = { sourcePath, "state=" .. state, "loader=server-remote" }
	if mapping.compose then
		for _, part in mapping.compose do
			table.insert(parts, ("%s=%d"):format(part.mountName, part.bundleId))
		end
	end
	if mapping.singleBundleId then
		table.insert(parts, ("bundle=%d"):format(mapping.singleBundleId))
	end
	return table.concat(parts, " · ")
end

function VfxBundleLoadService.start()
	if started then
		return
	end
	started = true
	VfxBundleLoadService.preloadCore()
end

function VfxBundleLoadService.stop()
	started = false
	records = {}
end

return VfxBundleLoadService
