--!strict
--[[
	Shared VFX bundle mount helpers (no InsertService — server supplies loaded clones).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VfxCloudBundleRegistry =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("VfxCloudBundleRegistry"))
local VfxSourceResolver = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSourceResolver")
)

local VFXSET_TAG = "VFXset"
local CLOUD_MANAGED_ATTR = "VfxCloudManaged"

export type LoadBundleFn = (bundleId: number) -> Instance?

local VfxBundleMount = {}

function VfxBundleMount.resolvePathSegments(path: string): { string }
	local segments: { string } = {}
	for segment in string.gmatch(path, "[^/]+") do
		if segment ~= "" then
			table.insert(segments, segment)
		end
	end
	return segments
end

function VfxBundleMount.ensureFolderPath(parent: Instance, path: string): Instance
	local current: Instance = parent
	for _, segment in VfxBundleMount.resolvePathSegments(path) do
		local nextChild = current:FindFirstChild(segment)
		if not nextChild then
			local folder = Instance.new("Folder")
			folder.Name = segment
			folder.Parent = current
			nextChild = folder
		end
		current = nextChild
	end
	return current
end

function VfxBundleMount.splitSourcePath(sourcePath: string): (string, string)
	local leafName = string.match(sourcePath, "([^/]+)$") or sourcePath
	local parentPath = string.match(sourcePath, "^(.*)/[^/]+$")
	if not parentPath then
		return "", leafName
	end
	return parentPath, leafName
end

function VfxBundleMount.mergeReplicatedStorageFallback(target: Folder, sourcePath: string)
	if not VfxCloudBundleRegistry.fallbackToReplicatedStorage then
		return
	end
	local rsRoot = VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
	if not rsRoot or rsRoot == target then
		return
	end
	for _, child in rsRoot:GetChildren() do
		if not target:FindFirstChild(child.Name) then
			child:Clone().Parent = target
		end
	end
end

function VfxBundleMount.applyOrchestrationDefaults(root: Instance, sourcePath: string)
	local mapping = VfxCloudBundleRegistry.getMapping(sourcePath)
	local defaults = if mapping then mapping.orchestrationDefaults else nil
	if not defaults then
		return
	end
	if typeof(defaults.defaultTarget) == "string" and root:GetAttribute("Target") == nil then
		root:SetAttribute("Target", defaults.defaultTarget)
	end
	if typeof(defaults.defaultTargetFollow) == "boolean" and root:GetAttribute("TargetFollow") == nil then
		root:SetAttribute("TargetFollow", defaults.defaultTargetFollow)
	end
end

function VfxBundleMount.tagVfxSetRoot(root: Instance, sourcePath: string?)
	if not CollectionService:HasTag(root, VFXSET_TAG) then
		CollectionService:AddTag(root, VFXSET_TAG)
	end
	root:SetAttribute(CLOUD_MANAGED_ATTR, true)
	if typeof(sourcePath) == "string" and sourcePath ~= "" then
		VfxBundleMount.applyOrchestrationDefaults(root, sourcePath)
	end
end

function VfxBundleMount.buildComposedRoot(
	sourcePath: string,
	mapping: VfxCloudBundleRegistry.SourceMapping,
	loadBundle: LoadBundleFn
): Folder?
	local compose = mapping.compose
	if not compose or #compose == 0 then
		return nil
	end

	local root = Instance.new("Folder")
	root.Name = string.match(sourcePath, "([^/]+)$") or "VfxCloudRoot"

	local mountParent = if mapping.parentMountPath and mapping.parentMountPath ~= ""
		then VfxBundleMount.ensureFolderPath(root, mapping.parentMountPath)
		else root

	for _, part in compose do
		local loaded = loadBundle(part.bundleId)
		if not loaded then
			root:Destroy()
			return nil
		end
		loaded.Name = part.mountName
		loaded.Parent = mountParent
	end

	-- Composed cloud mount is authoritative; RS merge duplicates trail profiles (phase1 + Orbit).
	VfxBundleMount.tagVfxSetRoot(root, sourcePath)
	return root
end

function VfxBundleMount.buildSingleBundleRoot(
	sourcePath: string,
	bundleId: number,
	loadBundle: LoadBundleFn
): Instance?
	local loaded = loadBundle(bundleId)
	if not loaded then
		return nil
	end

	local root: Instance
	if loaded:IsA("Folder") or loaded:IsA("Model") then
		root = loaded
		root.Name = string.match(sourcePath, "([^/]+)$") or root.Name
	else
		local wrapper = Instance.new("Folder")
		wrapper.Name = string.match(sourcePath, "([^/]+)$") or "VfxCloudRoot"
		loaded.Parent = wrapper
		root = wrapper
	end

	if root:IsA("Folder") then
		VfxBundleMount.mergeReplicatedStorageFallback(root :: Folder, sourcePath)
	end

	VfxBundleMount.tagVfxSetRoot(root, sourcePath)
	return root
end

function VfxBundleMount.isCloudManaged(instance: Instance): boolean
	return instance:GetAttribute(CLOUD_MANAGED_ATTR) == true
end

return VfxBundleMount
