--!strict
--[[
	Server cloud VFX loader — InsertService bundles → ReplicatedStorage at canonical sourcePath.
]]

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VfxCloudBundleRegistry =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("VfxCloudBundleRegistry"))
local VfxBundleMount = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("vfx"):WaitForChild("VfxBundleMount"))
local VfxSourceResolver = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSourceResolver")
)

type LoadState = "Queued" | "Loading" | "Ready" | "Failed"

type SourceRecord = {
	state: LoadState,
	root: Instance?,
}

local LOG_PREFIX = "[VfxBundleLoadService:Server]"

local records: { [string]: SourceRecord } = {}
local started = false

local VfxBundleLoadService = {}

local function getOrCreateRecord(sourcePath: string): SourceRecord
	local record = records[sourcePath]
	if not record then
		record = {
			state = "Queued",
			root = nil,
		}
		records[sourcePath] = record
	end
	return record
end

local function extractBundleRoot(box: Instance): Instance?
	for _, child in box:GetChildren() do
		if child:IsA("Model") or child:IsA("Folder") then
			return child
		end
	end
	return nil
end

local function loadBundleClone(bundleId: number): Instance?
	local ok, box = pcall(function()
		return InsertService:LoadAsset(bundleId)
	end)
	if not ok or not box then
		warn(LOG_PREFIX, "LoadAsset failed for bundle", bundleId, box)
		return nil
	end

	local src = extractBundleRoot(box)
	if not src then
		box:Destroy()
		warn(LOG_PREFIX, "Bundle has no Model/Folder child:", bundleId)
		return nil
	end

	local clone = src:Clone()
	clone.Parent = nil
	box:Destroy()
	return clone
end

local function removeCloudManagedAtPath(sourcePath: string)
	local parentPath, leafName = VfxBundleMount.splitSourcePath(sourcePath)
	if parentPath == "" then
		return
	end
	local parent = VfxSourceResolver.resolveReplicatedStoragePath(parentPath)
	if not parent then
		return
	end
	local existing = parent:FindFirstChild(leafName)
	if existing and VfxBundleMount.isCloudManaged(existing) then
		existing:Destroy()
	end
end

local function parentRootAtSourcePath(sourcePath: string, root: Instance)
	local parentPath, leafName = VfxBundleMount.splitSourcePath(sourcePath)
	local parent = if parentPath == ""
		then ReplicatedStorage
		else VfxBundleMount.ensureFolderPath(ReplicatedStorage, parentPath)

	local existing = parent:FindFirstChild(leafName)
	if existing then
		if VfxCloudBundleRegistry.useCloudBundles and VfxCloudBundleRegistry.getMapping(sourcePath) then
			if VfxBundleMount.isCloudManaged(existing) or not VfxCloudBundleRegistry.fallbackToReplicatedStorage then
				existing:Destroy()
			else
				-- Keep dev RS copy; mount cloud sibling is not supported — replace when cloud wins.
				existing:Destroy()
			end
		end
	end

	root.Name = leafName
	root.Parent = parent
end

local function loadSourcePath(sourcePath: string): LoadState
	local mapping = VfxCloudBundleRegistry.getMapping(sourcePath)
	if not mapping then
		return "Failed"
	end

	if not VfxCloudBundleRegistry.useCloudBundles then
		local rsRoot = VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
		if rsRoot then
			local record = getOrCreateRecord(sourcePath)
			record.root = rsRoot
			record.state = "Ready"
			return "Ready"
		end
		return "Failed"
	end

	removeCloudManagedAtPath(sourcePath)

	local root: Instance? = nil
	if mapping.singleBundleId then
		root = VfxBundleMount.buildSingleBundleRoot(sourcePath, mapping.singleBundleId, loadBundleClone)
	elseif mapping.compose then
		root = VfxBundleMount.buildComposedRoot(sourcePath, mapping, loadBundleClone)
	end

	local record = getOrCreateRecord(sourcePath)
	if root then
		parentRootAtSourcePath(sourcePath, root)
		record.root = root
		record.state = "Ready"
		return "Ready"
	end

	if VfxCloudBundleRegistry.fallbackToReplicatedStorage then
		local rsRoot = VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
		if rsRoot then
			record.root = rsRoot
			record.state = "Ready"
			return "Ready"
		end
	end

	record.state = "Failed"
	return "Failed"
end

function VfxBundleLoadService.getState(sourcePath: string): LoadState
	return getOrCreateRecord(sourcePath).state
end

function VfxBundleLoadService.isReady(sourcePath: string): boolean
	return VfxBundleLoadService.getState(sourcePath) == "Ready"
end

function VfxBundleLoadService.ensureLoaded(sourcePath: string): LoadState
	if not VfxCloudBundleRegistry.getMapping(sourcePath) then
		local rsRoot = VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
		return if rsRoot then "Ready" else "Failed"
	end

	local record = getOrCreateRecord(sourcePath)
	if record.state == "Ready" and record.root and record.root.Parent then
		VfxBundleMount.applyOrchestrationDefaults(record.root, sourcePath)
		return "Ready"
	end
	if record.state == "Loading" then
		while record.state == "Loading" do
			task.wait()
		end
		return record.state
	end

	record.state = "Loading"
	local finalState = loadSourcePath(sourcePath)
	record.state = finalState
	return finalState
end

function VfxBundleLoadService.invalidate(sourcePath: string)
	removeCloudManagedAtPath(sourcePath)
	records[sourcePath] = nil
end

function VfxBundleLoadService.reload(sourcePath: string): LoadState
	VfxBundleLoadService.invalidate(sourcePath)
	return VfxBundleLoadService.ensureLoaded(sourcePath)
end

function VfxBundleLoadService.getStatusLine(sourcePath: string): string
	local mapping = VfxCloudBundleRegistry.getMapping(sourcePath)
	if not mapping then
		return ("%s: (no cloud mapping)"):format(sourcePath)
	end
	local state = VfxBundleLoadService.getState(sourcePath)
	local parts = { sourcePath, "state=" .. state, "loader=server" }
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

function VfxBundleLoadService.preloadCore()
	for _, sourcePath in VfxCloudBundleRegistry.getCorePreloadSourcePaths() do
		task.spawn(function()
			VfxBundleLoadService.ensureLoaded(sourcePath)
		end)
	end
end

function VfxBundleLoadService.start()
	if started then
		return
	end
	started = true
	VfxBundleLoadService.preloadCore()
end

return VfxBundleLoadService
