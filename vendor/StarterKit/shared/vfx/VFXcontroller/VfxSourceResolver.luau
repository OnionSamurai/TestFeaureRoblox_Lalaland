--!strict
--[[
	Resolves orchestrator `sourcePath` to a live Instance root.
	Client registers a cloud cache resolver; otherwise falls back to ReplicatedStorage paths.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DEFAULT_TAG_NAME = "VFXset"

local cloudResolver: ((sourcePath: string) -> Instance?)? = nil

local VfxSourceResolver = {}

local function resolvePath(root: Instance, path: string): Instance?
	local current: Instance? = root
	for segment in string.gmatch(path, "[^/]+") do
		if segment ~= "" then
			if not current then
				return nil
			end
			current = current:FindFirstChild(segment)
		end
	end
	return current
end

function VfxSourceResolver.registerCloudResolver(resolver: ((sourcePath: string) -> Instance?)?)
	cloudResolver = resolver
end

function VfxSourceResolver.resolveReplicatedStoragePath(sourcePath: string): Instance?
	return resolvePath(ReplicatedStorage, sourcePath)
end

function VfxSourceResolver.resolveSourceRoot(sourcePath: string): Instance?
	if cloudResolver then
		local cloudRoot = cloudResolver(sourcePath)
		if cloudRoot then
			return cloudRoot
		end
	end
	return VfxSourceResolver.resolveReplicatedStoragePath(sourcePath)
end

function VfxSourceResolver.getSourceRoots(sourcePath: string?, tagName: string?): { Instance }
	if sourcePath and sourcePath ~= "" then
		local root = VfxSourceResolver.resolveSourceRoot(sourcePath)
		if root then
			return { root }
		end
		warn("[VfxSourceResolver] sourcePath not found:", sourcePath)
		return {}
	end

	local resolvedTag = if tagName and tagName ~= "" then tagName else DEFAULT_TAG_NAME
	return CollectionService:GetTagged(resolvedTag)
end

return VfxSourceResolver
