--!strict

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrailDirector = require(Shared:WaitForChild("vfx"):WaitForChild("components"):WaitForChild("TrailDirector"))
local TargetResolver = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TargetResolver"))

type Payload = {
	tagName: string?,
	sourcePath: string?,
	spawnCFrame: CFrame?,
	preferResolvedTarget: boolean?,
}

local DEFAULT_TAG_NAME = "VFXset"
local PROFILE_TAG = "TrailSpiralProfile"
local EMIT_COUNT_ATTR = "EmitCount"
local EMIT_DELAY_ATTR = "EmitDelay"
local EMIT_DURATION_ATTR = "EmitDuration"
local DEFAULT_EMIT_COUNT = 1
local DEFAULT_EMIT_DURATION = 0
local DEFAULT_TEMPLATE_NAME = "Trail_model"
local TEMPLATE_FALLBACK_NAME = "TrailBeam"
local CLEANUP_PADDING_SEC = 0.1

local TaggedTrailSpiralOrchestrator = {}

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

local function getSourceRoots(payload: Payload?): { Instance }
	if payload and payload.sourcePath and payload.sourcePath ~= "" then
		local byPath = resolvePath(ReplicatedStorage, payload.sourcePath)
		if byPath then
			return { byPath }
		end
		warn("[TaggedTrailSpiralOrchestrator] sourcePath not found in ReplicatedStorage:", payload.sourcePath)
		return {}
	end

	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME
	return CollectionService:GetTagged(tagName)
end

local function getNumericAttribute(instance: Instance, attrName: string): number?
	local value = instance:GetAttribute(attrName)
	if typeof(value) == "number" then
		return value
	end
	return nil
end

local function removeTagRecursively(root: Instance, tagName: string)
	if CollectionService:HasTag(root, tagName) then
		CollectionService:RemoveTag(root, tagName)
	end

	for _, descendant in root:GetDescendants() do
		if CollectionService:HasTag(descendant, tagName) then
			CollectionService:RemoveTag(descendant, tagName)
		end
	end
end

local function getWorldCFrame(instance: Instance): CFrame?
	if instance:IsA("Model") then
		return instance:GetPivot()
	elseif instance:IsA("BasePart") then
		return instance.CFrame
	elseif instance:IsA("Attachment") then
		return instance.WorldCFrame
	end

	-- Fallback for container profiles (e.g. Folder): use first usable descendant as center anchor.
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("Attachment") then
			return descendant.WorldCFrame
		elseif descendant:IsA("BasePart") then
			return descendant.CFrame
		end
	end

	return nil
end

local function getTemplateModelByName(templateName: string): Model?
	local match = ReplicatedStorage:FindFirstChild(templateName, true)
	if match and match:IsA("Model") then
		return match
	end
	return nil
end

local function getTemplateInstanceByName(templateName: string): Instance?
	local match = ReplicatedStorage:FindFirstChild(templateName, true)
	if not match then
		return nil
	end
	if match:IsA("Model") or match:IsA("BasePart") or match:IsA("Attachment") then
		return match
	end
	return nil
end

local function copyAttributes(source: Instance, target: Instance)
	for attrName, value in source:GetAttributes() do
		target:SetAttribute(attrName, value)
	end
end

local function findProfileTemplateSource(profile: Instance): Instance?
	local templateName = profile:GetAttribute("TrailTemplateName")
	if typeof(templateName) == "string" and templateName ~= "" then
		local named = getTemplateInstanceByName(templateName)
		if named then
			return named
		end
	end

	-- Fallback 1: common profile-local source object.
	local localNamed = profile:FindFirstChild(TEMPLATE_FALLBACK_NAME, true)
	if localNamed and (localNamed:IsA("Model") or localNamed:IsA("BasePart") or localNamed:IsA("Attachment")) then
		return localNamed
	end

	-- Fallback 2: any TrailBeam-tagged object under this profile.
	for _, descendant in profile:GetDescendants() do
		if CollectionService:HasTag(descendant, "TrailBeam") then
			if descendant:IsA("Model") or descendant:IsA("BasePart") or descendant:IsA("Attachment") then
				return descendant
			end
		end
	end

	-- Fallback 3: legacy global model template.
	return getTemplateModelByName(DEFAULT_TEMPLATE_NAME)
end

local function cloneSourceAsModel(source: Instance): Model?
	if not source.Archivable then
		warn("[TaggedTrailSpiralOrchestrator] Template source is not archivable:", source:GetFullName())
		return nil
	end

	if source:IsA("Model") then
		return source:Clone()
	end

	if source:IsA("BasePart") then
		local container = Instance.new("Model")
		container.Name = source.Name
		source:Clone().Parent = container
		return container
	end

	if source:IsA("Attachment") then
		local ancestor: Instance? = source.Parent
		while ancestor and not ancestor:IsA("BasePart") and not ancestor:IsA("Model") do
			ancestor = ancestor.Parent
		end
		if ancestor and ancestor.Archivable then
			if ancestor:IsA("Model") then
				return ancestor:Clone()
			end
			local container = Instance.new("Model")
			container.Name = ancestor.Name
			local partClone = (ancestor :: BasePart):Clone()
			partClone.Parent = container
			return container
		end
		warn("[TaggedTrailSpiralOrchestrator] Attachment template needs BasePart/Model ancestor:", source:GetFullName())
	end

	return nil
end

local function findProfileDescendants(root: Instance): { Instance }
	local profiles = {}
	if CollectionService:HasTag(root, PROFILE_TAG) then
		table.insert(profiles, root)
	end
	for _, descendant in root:GetDescendants() do
		if CollectionService:HasTag(descendant, PROFILE_TAG) then
			table.insert(profiles, descendant)
		end
	end
	return profiles
end

local function getMaxTrailLifetime(root: Instance): number
	local maxLifetime = 0
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Trail") then
			maxLifetime = math.max(maxLifetime, descendant.Lifetime)
		end
	end
	return maxLifetime
end

local function spawnTrailFromProfile(profile: Instance, rootTagName: string, payload: Payload?): Model?
	local templateSource = findProfileTemplateSource(profile)
	if not templateSource then
		warn(
			"[TaggedTrailSpiralOrchestrator] No template source found. Set TrailTemplateName or add TrailBeam under profile:",
			profile:GetFullName()
		)
		return nil
	end

	local clone = cloneSourceAsModel(templateSource)
	if not clone then
		return nil
	end

	-- Profile tagged object itself is the orbit center.
	local centerCF = getWorldCFrame(profile)
	if not centerCF then
		warn("[TaggedTrailSpiralOrchestrator] Profile center must be Model/BasePart/Attachment:", profile:GetFullName())
		return nil
	end

	removeTagRecursively(clone, rootTagName)
	copyAttributes(profile, clone)
	TargetResolver.applyResolvedTargetAttributes(profile, clone)
	local preferResolvedTarget = payload and payload.preferResolvedTarget == true
	local followRoot = if preferResolvedTarget then nil else TargetResolver.resolveFollowRoot(profile)
	if followRoot and TargetResolver.shouldFollowTarget(profile) then
		clone.Parent = followRoot
	else
		clone.Parent = Workspace
	end
	local spawnCF = TargetResolver.resolveSpawnCFrame(
		profile,
		payload and payload.spawnCFrame or nil,
		preferResolvedTarget
	)
	if spawnCF then
		clone:PivotTo(spawnCF)
	else
		clone:PivotTo(centerCF)
	end
	return clone
end

function TaggedTrailSpiralOrchestrator.play(payload: Payload?)
	local sourceRoots = getSourceRoots(payload)
	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME

	for _, root in sourceRoots do
		local profiles = findProfileDescendants(root)
		for _, profile in profiles do
			local profileRef = profile
			local emitCount = math.max(1, math.floor(getNumericAttribute(profileRef, EMIT_COUNT_ATTR) or DEFAULT_EMIT_COUNT))
			local emitDelay = math.max(0, getNumericAttribute(profileRef, EMIT_DELAY_ATTR) or 0)
			local emitDuration = math.max(0, getNumericAttribute(profileRef, EMIT_DURATION_ATTR) or DEFAULT_EMIT_DURATION)
			local cycleSpacing = emitDelay + emitDuration

			for cycleIndex = 0, emitCount - 1 do
				local playAt = emitDelay + (cycleSpacing * cycleIndex)
				local rootTagName = tagName
				task.delay(playAt, function()
					local clone = spawnTrailFromProfile(profileRef, rootTagName, payload)
					if not clone then
						return
					end
					TrailDirector.play({
						model = clone,
					})
					local cleanupDelay = emitDuration + getMaxTrailLifetime(clone) + CLEANUP_PADDING_SEC
					task.delay(cleanupDelay, function()
						if clone.Parent ~= nil then
							clone:Destroy()
						end
					end)
				end)
			end
		end
	end
end

return TaggedTrailSpiralOrchestrator
