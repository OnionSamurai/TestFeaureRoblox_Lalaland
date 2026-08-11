--!strict

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrailDirector = require(Shared:WaitForChild("vfx"):WaitForChild("components"):WaitForChild("TrailDirector"))
local TargetResolver = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TargetResolver"))
local VfxSourceResolver = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSourceResolver"))
local VfxSpawnDebug = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSpawnDebug"))
local VfxStyle = require(Shared:WaitForChild("vfx"):WaitForChild("VfxStyle"))
local VfxStyleApply = require(Shared:WaitForChild("vfx"):WaitForChild("VfxStyleApply"))
local TrailRigVisibility = require(Shared:WaitForChild("vfx"):WaitForChild("components"):WaitForChild("TrailRigVisibility"))

type Payload = {
	tagName: string?,
	sourcePath: string?,
	spawnCFrame: CFrame?,
	preferResolvedTarget: boolean?,
	vfxStyle: VfxStyle.VfxStyle?,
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
local DUAL_ORBIT_MOUNT_NAME = "Asset_VFX_Dual_orbit_trail"
local CLEANUP_PADDING_SEC = 0.1

local TRAIL_BEHAVIOR_HEAL = "Heal"
local HEAL_SPIRAL_DURATION_SEC = 0.45
local HEAL_RETURN_DURATION_SEC = 0.7
local HEAL_DESTROY_TAIL_SEC = 0.6

local TaggedTrailSpiralOrchestrator = {}

local function getSourceRoots(payload: Payload?): { Instance }
	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME
	return VfxSourceResolver.getSourceRoots(if payload then payload.sourcePath else nil, tagName)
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
	if match:IsA("Model") or match:IsA("Folder") or match:IsA("BasePart") or match:IsA("Attachment") then
		return match
	end
	return nil
end

local function copyAttributes(source: Instance, target: Instance)
	for attrName, value in source:GetAttributes() do
		target:SetAttribute(attrName, value)
	end
end

local function countTrailInstances(root: Instance): number
	local count = 0
	if root:IsA("Trail") then
		count += 1
	end
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Trail") then
			count += 1
		end
	end
	return count
end

local function isUsableTrailTemplateRoot(inst: Instance): boolean
	return inst:IsA("Model") or inst:IsA("Folder") or inst:IsA("BasePart") or inst:IsA("Attachment")
end

-- Profile mounts (profile1) hold TrailSpiralProfile markers + particles — never clone them as trail rigs.
local function isProfileMarkerMount(inst: Instance, profile: Instance): boolean
	if inst == profile or profile:IsDescendantOf(inst) then
		return true
	end
	if CollectionService:HasTag(inst, PROFILE_TAG) then
		return true
	end
	for _, descendant in inst:GetDescendants() do
		if CollectionService:HasTag(descendant, PROFILE_TAG) then
			return true
		end
	end
	return false
end

local function isHealTrailBehavior(instance: Instance): boolean
	local value = instance:GetAttribute("TrailBehavior")
	if typeof(value) ~= "string" or value == "" then
		return false
	end
	local lowered = string.lower(value)
	return lowered == string.lower(TRAIL_BEHAVIOR_HEAL) or lowered == "trailspiral_heal"
end

local function ensureHealTrailBehavior(profile: Instance, clone: Model, sourcePath: string?)
	if isHealTrailBehavior(clone) or isHealTrailBehavior(profile) then
		return
	end
	-- Cloud Heal compose markers may omit TrailBehavior; route to TrailSpiral_heal.
	local path = if typeof(sourcePath) == "string" then string.lower(sourcePath) else ""
	if string.find(path, "/heal", 1, true) ~= nil or string.find(path, "skills/heal", 1, true) ~= nil then
		clone:SetAttribute("TrailBehavior", TRAIL_BEHAVIOR_HEAL)
	end
end

local function getOrbitMountName(profile: Instance): string
	local current: Instance? = profile.Parent
	while current do
		local parent = current.Parent
		if parent and parent.Name == "Orbit" then
			return current.Name
		end
		current = parent
	end
	return profile.Name
end

local function getProfileCloneName(profile: Instance): string
	local mount = getOrbitMountName(profile)
	if profile:GetAttribute("CounterClockwise") == true then
		return mount .. "_ccw"
	end
	if profile:GetAttribute("Clockwise") == true then
		return mount .. "_cw"
	end
	return profile.Name
end

local function findDualOrbitTemplateNearProfile(profile: Instance): Instance?
	local current: Instance? = profile
	while current do
		if current.Name == "Orbit" then
			-- 1) Explicit dual-orbit mount (Model or Folder from cloud compose).
			local dual = current:FindFirstChild(DUAL_ORBIT_MOUNT_NAME)
			if dual and isUsableTrailTemplateRoot(dual) and not isProfileMarkerMount(dual, profile) then
				return dual
			end

			-- 2) Sibling with real Trail instances (skip profile1 particle mounts).
			local bestWithTrails: Instance? = nil
			local bestTrailCount = 0
			for _, child in current:GetChildren() do
				if not isUsableTrailTemplateRoot(child) then
					continue
				end
				if isProfileMarkerMount(child, profile) then
					continue
				end
				local trails = countTrailInstances(child)
				if trails > bestTrailCount then
					bestTrailCount = trails
					bestWithTrails = child
				end
			end
			if bestWithTrails then
				return bestWithTrails
			end

			-- 3) Sibling tagged TrailBeam that is not a profile marker mount.
			for _, child in current:GetChildren() do
				if isProfileMarkerMount(child, profile) then
					continue
				end
				if CollectionService:HasTag(child, "TrailBeam") and isUsableTrailTemplateRoot(child) then
					return child
				end
				for _, descendant in child:GetDescendants() do
					if CollectionService:HasTag(descendant, "TrailBeam") and isUsableTrailTemplateRoot(descendant) then
						if child:IsA("Model") or child:IsA("Folder") or child:IsA("BasePart") then
							if not isProfileMarkerMount(child, profile) then
								return child
							end
						else
							return descendant
						end
					end
				end
			end
			return nil
		end
		current = current.Parent
	end
	return nil
end

local function findProfileTemplateSource(profile: Instance): Instance?
	local templateName = profile:GetAttribute("TrailTemplateName")
	if typeof(templateName) == "string" and templateName ~= "" then
		local named = getTemplateInstanceByName(templateName)
		if named and not isProfileMarkerMount(named, profile) then
			return named
		end
	end

	-- Heal cloud layout: dual-orbit template is a sibling under Profile/Orbit, not under the marker.
	local dualOrbit = findDualOrbitTemplateNearProfile(profile)
	if dualOrbit then
		return dualOrbit
	end

	-- Named dual-orbit anywhere under RS (cloud compose may relocate).
	local namedDual = getTemplateInstanceByName(DUAL_ORBIT_MOUNT_NAME)
	if namedDual and not isProfileMarkerMount(namedDual, profile) then
		return namedDual
	end

	-- Fallback 1: common profile-local source object (must contain Trails — not particle-only).
	local localNamed = profile:FindFirstChild(TEMPLATE_FALLBACK_NAME, true)
	if localNamed
		and isUsableTrailTemplateRoot(localNamed)
		and countTrailInstances(localNamed) > 0
	then
		return localNamed
	end

	-- Fallback 2: TrailBeam-tagged object under this profile that actually has Trails.
	for _, descendant in profile:GetDescendants() do
		if CollectionService:HasTag(descendant, "TrailBeam") and isUsableTrailTemplateRoot(descendant) then
			if countTrailInstances(descendant) > 0 then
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

	if source:IsA("Folder") then
		local container = Instance.new("Model")
		container.Name = source.Name
		for _, child in source:GetChildren() do
			child:Clone().Parent = container
		end
		return container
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

local function isLeafProfile(profile: Instance): boolean
	for _, descendant in profile:GetDescendants() do
		if CollectionService:HasTag(descendant, PROFILE_TAG) then
			return false
		end
	end
	return true
end

-- All leaf profiles per Orbit mount (dual orbit = CW + CCW leaves under one mount).
local function findPlayableProfiles(root: Instance): { Instance }
	local profileFolder = root:FindFirstChild("Profile")
	local orbitFolder = if profileFolder then profileFolder:FindFirstChild("Orbit") else nil
	if orbitFolder then
		local out: { Instance } = {}
		local seen: { [Instance]: boolean } = {}
		for _, mountChild in orbitFolder:GetChildren() do
			local candidates: { Instance } = {}
			if CollectionService:HasTag(mountChild, PROFILE_TAG) then
				table.insert(candidates, mountChild)
			end
			for _, descendant in mountChild:GetDescendants() do
				if CollectionService:HasTag(descendant, PROFILE_TAG) then
					table.insert(candidates, descendant)
				end
			end
			for _, candidate in candidates do
				if isLeafProfile(candidate) and not seen[candidate] then
					seen[candidate] = true
					table.insert(out, candidate)
				end
			end
		end
		if #out > 0 then
			return out
		end
	end
	return findProfileDescendants(root)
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

local function estimatePlaybackCleanupSec(clone: Model, profile: Instance, emitDuration: number): number
	local speed = getNumericAttribute(clone, "Speed") or getNumericAttribute(profile, "Speed") or 1
	speed = if speed > 0 then speed else 1
	if isHealTrailBehavior(clone) or isHealTrailBehavior(profile) then
		local durationSec = HEAL_SPIRAL_DURATION_SEC / speed
		local returnSec = (getNumericAttribute(clone, "ReturnDurationSec")
			or getNumericAttribute(profile, "ReturnDurationSec")
			or HEAL_RETURN_DURATION_SEC) / speed
		return emitDuration + durationSec + returnSec + HEAL_DESTROY_TAIL_SEC + getMaxTrailLifetime(clone)
	end
	return emitDuration + getMaxTrailLifetime(clone) + CLEANUP_PADDING_SEC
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
	clone.Name = getProfileCloneName(profile)

	local trailCount = countTrailInstances(clone)
	if trailCount == 0 then
		warn(
			"[TaggedTrailSpiralOrchestrator] Trail template has 0 Trail instances — refusing particle profile clone.",
			"profile=",
			profile:GetFullName(),
			"template=",
			templateSource:GetFullName(),
			"Expected sibling",
			DUAL_ORBIT_MOUNT_NAME,
			"under Profile/Orbit with TrailBeam + Trail."
		)
		VfxSpawnDebug.warn("trailTemplateMissingTrails", "Trail template has no Trail instances", {
			profile = profile:GetFullName(),
			template = templateSource:GetFullName(),
			expectedMount = DUAL_ORBIT_MOUNT_NAME,
		})
		clone:Destroy()
		return nil
	end

	-- Profile tagged object itself is the orbit center.
	local centerCF = getWorldCFrame(profile)
	if not centerCF then
		warn("[TaggedTrailSpiralOrchestrator] Profile center must be Model/BasePart/Attachment:", profile:GetFullName())
		clone:Destroy()
		return nil
	end

	removeTagRecursively(clone, rootTagName)
	copyAttributes(profile, clone)
	TargetResolver.applyResolvedTargetAttributes(profile, clone)
	ensureHealTrailBehavior(profile, clone, payload and payload.sourcePath)
	local style = VfxStyle.normalize(payload and payload.vfxStyle)
	VfxStyleApply.applyTrailModel(clone, style)
	if isHealTrailBehavior(clone) or isHealTrailBehavior(profile) then
		clone:SetAttribute("HideMoverMesh", true)
		clone:SetAttribute("ResetAfterPlay", true)
		TrailRigVisibility.hideRig(clone)
	end

	local preferResolvedTarget = payload and payload.preferResolvedTarget == true
	-- Trail orbit follow is handled in TrailSpiral_* via Target/HRP — never parent clone to character.
	clone.Parent = Workspace
	local spawnCF = TargetResolver.resolveSpawnCFrame(
		profile,
		payload and payload.spawnCFrame or nil,
		preferResolvedTarget
	)
	if not spawnCF and payload and payload.spawnCFrame then
		spawnCF = payload.spawnCFrame
	end
	if spawnCF then
		clone:PivotTo(spawnCF)
	else
		clone:PivotTo(centerCF)
	end
	VfxSpawnDebug.logSpawnTree(clone, "trailSpawnTree", {
		profile = profile:GetFullName(),
		template = templateSource:GetFullName(),
		resetAfterPlay = clone:GetAttribute("ResetAfterPlay") == true,
		hideMoverMesh = clone:GetAttribute("HideMoverMesh") == true,
		trailBehavior = clone:GetAttribute("TrailBehavior"),
		spawnCFrame = VfxSpawnDebug.summarizeCFrame(spawnCF or centerCF),
		trailCount = trailCount,
	})
	return clone
end

function TaggedTrailSpiralOrchestrator.play(payload: Payload?)
	local sourceRoots = getSourceRoots(payload)
	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME
	local style = VfxStyle.normalize(payload and payload.vfxStyle)

	for _, root in sourceRoots do
		local profiles = findPlayableProfiles(root)
		VfxSpawnDebug.info("trailProfilesResolved", "Trail spiral profiles for root", {
			root = root:GetFullName(),
			profileCount = #profiles,
			profiles = (function()
				local names = {}
				for _, profile in profiles do
					table.insert(names, profile:GetFullName())
				end
				return names
			end)(),
		})
		if #profiles == 0 then
			warn(
				"[TaggedTrailSpiralOrchestrator] No TrailSpiralProfile leaves under",
				root:GetFullName(),
				"— orbit tag alone does not drive trails; tag CW/CCW markers with TrailSpiralProfile."
			)
		end
		for _, profile in profiles do
			local profileRef = profile
			local assetCount = math.max(1, math.floor(getNumericAttribute(profileRef, EMIT_COUNT_ATTR) or DEFAULT_EMIT_COUNT))
			-- Whole-unit burst: style.count overrides profile EmitCount cycles.
			local emitCount = VfxStyleApply.resolveBurstCount(style, assetCount)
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
					local cleanupDelay = estimatePlaybackCleanupSec(clone, profileRef, emitDuration)
					VfxSpawnDebug.info("trailCleanupScheduled", "Scheduled trail clone cleanup", {
						clone = clone:GetFullName(),
						cleanupDelaySec = cleanupDelay,
					})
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
