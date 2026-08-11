--!strict

local Players = game:GetService("Players")

local TARGET_ATTR = "Target"
local TARGET_FOLLOW_ATTR = "TargetFollow"
local SELF_TARGET_Y_OFFSET = 0

local VALID_TARGET_MODES = {
	hrp = true,
	humanoidrootpart = true,
	character = true,
	self = true,
	player = true,
}

local TargetResolver = {}
local DEBUG_TARGET_RESOLVER = false

local function debugLog(...)
	if not DEBUG_TARGET_RESOLVER then
		return
	end
	print("[TargetResolver]", ...)
end

local function normalizeTargetMode(value: any): string?
	if typeof(value) == "boolean" then
		return if value then "hrp" else nil
	end
	if typeof(value) ~= "string" then
		return nil
	end

	local trimmed = string.lower(string.gsub(value, "^%s*(.-)%s*$", "%1"))
	if trimmed == "" then
		return nil
	end
	if VALID_TARGET_MODES[trimmed] then
		return trimmed
	end
	return nil
end

local function getLocalHumanoidRootPart(): BasePart?
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return nil
	end
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function resolveTargetModeFromAncestry(instanceWithTargetAttr: Instance): (string?, Instance?)
	local current: Instance? = instanceWithTargetAttr
	while current do
		local targetMode = normalizeTargetMode(current:GetAttribute(TARGET_ATTR))
		if targetMode then
			return targetMode, current
		end
		current = current.Parent
	end
	return nil, nil
end

local function resolveFollowPreferenceFromAncestry(instanceWithTargetAttr: Instance): (boolean?, Instance?)
	local current: Instance? = instanceWithTargetAttr
	while current do
		local value = current:GetAttribute(TARGET_FOLLOW_ATTR)
		if typeof(value) == "boolean" then
			return value, current
		end
		current = current.Parent
	end
	return nil, nil
end

function TargetResolver.shouldFollowTarget(instanceWithTargetAttr: Instance): boolean
	local targetMode = select(1, resolveTargetModeFromAncestry(instanceWithTargetAttr))
	if not targetMode then
		return false
	end
	local followValue, followSource = resolveFollowPreferenceFromAncestry(instanceWithTargetAttr)
	if followValue == false then
		debugLog(
			"Target follow disabled by attribute on",
			(followSource and followSource:GetFullName() or instanceWithTargetAttr:GetFullName())
		)
		return false
	end
	if followValue == true then
		debugLog(
			"Target follow enabled by attribute on",
			(followSource and followSource:GetFullName() or instanceWithTargetAttr:GetFullName())
		)
	else
		debugLog("Target follow defaulted to enabled for", instanceWithTargetAttr:GetFullName())
	end
	return true
end

function TargetResolver.getResolvedTargetMode(instanceWithTargetAttr: Instance): string?
	return select(1, resolveTargetModeFromAncestry(instanceWithTargetAttr))
end

function TargetResolver.applyResolvedTargetAttributes(sourceInstance: Instance, targetInstance: Instance)
	local targetMode = TargetResolver.getResolvedTargetMode(sourceInstance)
	if targetMode and targetInstance:GetAttribute(TARGET_ATTR) == nil then
		targetInstance:SetAttribute(TARGET_ATTR, targetMode)
		debugLog("Applied inherited Target to clone:", targetMode, "on", targetInstance:GetFullName())
	end

	local followValue = select(1, resolveFollowPreferenceFromAncestry(sourceInstance))
	if typeof(followValue) == "boolean" and targetInstance:GetAttribute(TARGET_FOLLOW_ATTR) == nil then
		targetInstance:SetAttribute(TARGET_FOLLOW_ATTR, followValue)
		debugLog("Applied inherited TargetFollow to clone:", followValue, "on", targetInstance:GetFullName())
	end
end

function TargetResolver.resolveFollowRoot(instanceWithTargetAttr: Instance): BasePart?
	local targetMode, sourceInstance = resolveTargetModeFromAncestry(instanceWithTargetAttr)
	if not targetMode then
		debugLog("FollowRoot skipped: no valid Target mode on", instanceWithTargetAttr:GetFullName())
		return nil
	end
	local hrp = getLocalHumanoidRootPart()
	if not hrp then
		debugLog("FollowRoot failed: HumanoidRootPart missing for", instanceWithTargetAttr:GetFullName())
		return nil
	end
	debugLog(
		"FollowRoot resolved:",
		targetMode,
		"from",
		(sourceInstance and sourceInstance:GetFullName() or "unknown"),
		"->",
		hrp:GetFullName()
	)
	return hrp
end

function TargetResolver.resolveSpawnCFrame(
	instanceWithTargetAttr: Instance,
	snapshotCFrame: CFrame?,
	preferSnapshotCFrame: boolean?
): CFrame?
	if preferSnapshotCFrame == true and snapshotCFrame then
		debugLog(
			"SpawnCFrame forced from payload snapshot for",
			instanceWithTargetAttr:GetFullName()
		)
		return snapshotCFrame
	end
	local targetMode, sourceInstance = resolveTargetModeFromAncestry(instanceWithTargetAttr)
	if not targetMode then
		-- Folder / untagged roots still need harness/battle snapshot (otherwise world origin).
		if snapshotCFrame then
			debugLog(
				"SpawnCFrame using payload snapshot (no Target attr) for",
				instanceWithTargetAttr:GetFullName()
			)
			return snapshotCFrame
		end
		debugLog("SpawnCFrame skipped: no valid Target mode on", instanceWithTargetAttr:GetFullName())
		return nil
	end
	local shouldFollow = TargetResolver.shouldFollowTarget(instanceWithTargetAttr)
	if shouldFollow then
		local hrpNow = getLocalHumanoidRootPart()
		if hrpNow then
			local followCF = hrpNow.CFrame
			if targetMode == "self" then
				followCF = followCF + Vector3.new(0, SELF_TARGET_Y_OFFSET, 0)
			end
			debugLog(
				"SpawnCFrame using realtime target (ignoring snapshot) for",
				instanceWithTargetAttr:GetFullName(),
				"target from",
				(sourceInstance and sourceInstance:GetFullName() or "unknown")
			)
			return followCF
		end
		debugLog("SpawnCFrame realtime target failed: HumanoidRootPart missing for", instanceWithTargetAttr:GetFullName())
		if snapshotCFrame then
			return snapshotCFrame
		end
		return nil
	end
	if snapshotCFrame then
		debugLog(
			"SpawnCFrame using T-press snapshot (TargetFollow=false) for",
			instanceWithTargetAttr:GetFullName(),
			"target from",
			(sourceInstance and sourceInstance:GetFullName() or "unknown")
		)
		return snapshotCFrame
	end
	local hrp = getLocalHumanoidRootPart()
	if hrp then
		local fallbackCF = hrp.CFrame
		if targetMode == "self" then
			fallbackCF = fallbackCF + Vector3.new(0, SELF_TARGET_Y_OFFSET, 0)
		end
		debugLog(
			"SpawnCFrame fallback from current HRP for",
			instanceWithTargetAttr:GetFullName(),
			"target from",
			(sourceInstance and sourceInstance:GetFullName() or "unknown")
		)
		return fallbackCF
	end
	debugLog("SpawnCFrame failed: HumanoidRootPart missing for", instanceWithTargetAttr:GetFullName())
	return nil
end

return TargetResolver
