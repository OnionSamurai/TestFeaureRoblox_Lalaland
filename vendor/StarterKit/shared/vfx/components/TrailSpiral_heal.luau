--!strict
-- Spiral trail preview for Workspace/Trail_model.

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local MODEL_NAME = "Trail_model"
local CENTER_TAG = "TrailCenter"
local MOVER_ATTACHMENT_TAGS = { "TrailBeam" }
local MOVER_OBJECT_TAG = "TrailBeam"
local MOVER_FOLLOWER_PART_TAG = "TrailBeam" -- Optional part/model to move when mover is an Attachment

-- Spiral config
local START_RADIUS = 15
local END_RADIUS = 10 -- Set to 0 to finish at center.
local HEIGHT = 25
local DURATION_SEC = 0.45 -- Lower = faster.
local REVOLUTIONS = 1.0 -- How many turns from start to end.
local TAPER_POWER = 1 -- Higher = stays wider early, tapers more near end.
local LEAN_TO_CENTER = false -- false = orbit around center without self-spin
local FOLLOW_PATH_TANGENT = true -- main TrailBeam path follows curve direction
local RETURN_DURATION_SEC = 0.7 -- Heal only: time to return to center/original after reaching top.
local RETURN_EASE_POWER = 0.3 -- 1 = linear, >1 slower start/faster end, <1 faster start.
local RETURN_TARGET_MODE = "Center" -- "Center" or "Original"
local DEBUG_LOG = false
-- Runtime default should be single-instance playback.
-- Clone mode is useful for previewing layered bursts but can look like duplicate spawning.
local EMIT_CLONE_MODE = false
local DESTROY_DELAY_AFTER_END_SEC = 0.6
local EMIT_BURST_COUNT = 2 -- how many clone emissions per key press
local EMIT_BURST_STEP_SEC = 0.04 -- delay between burst clones
local EMIT_USE_CROSS_PLANE = true -- alternate clones rotated for volumetric look
local EMIT_CROSS_PLANE_AXIS = "X" -- "X" | "Y" | "Z"
local EMIT_CROSS_PLANE_X_DEG = 90

-- TEMP PREVIEW BLOCK (remove later):
-- If true, parts tagged with `orbit` are animated directly for smoother preview motion.
local TEMP_USE_TAGGED_ORBIT = true
local TEMP_ORBIT_TAG = "orbit"
local TEMP_FOLLOW_PATH_TANGENT = true -- true = front points along the orbit curve
local TEMP_FORWARD_ROTATION_OFFSET = CFrame.new() -- Adjust if mesh front axis differs

local TAU = math.pi * 2
local activeModels: { [Model]: boolean } = setmetatable({}, { __mode = "k" })

type PartData = {
	attachment: Attachment,
	trails: { Trail },
	originalCFrame: CFrame,
}

type TaggedPartData = {
	part: BasePart,
	originalCF: CFrame,
	phaseOffset: number,
}

type TaggedAttachmentData = {
	attachment: Attachment,
	originalCFrame: CFrame,
	phaseOffset: number,
}

type FollowerPartData = {
	part: BasePart,
	originalCF: CFrame,
	localToMover: CFrame?,
}

local function dlog(...: any)
	if DEBUG_LOG then
		print("[TrailSpiralPreview]", ...)
	end
end

local function readNumberAttribute(inst: Instance, name: string, fallback: number): number
	local v = inst:GetAttribute(name)
	if typeof(v) == "number" then
		return v
	end
	return fallback
end

local function readBoolAttribute(inst: Instance, name: string, fallback: boolean): boolean
	local v = inst:GetAttribute(name)
	if typeof(v) == "boolean" then
		return v
	end
	return fallback
end

local function readVector3Attribute(inst: Instance, name: string, fallback: Vector3): Vector3
	local v = inst:GetAttribute(name)
	if typeof(v) == "Vector3" then
		return v
	end
	return fallback
end

local function readColorSequenceAttribute(inst: Instance, name: string): ColorSequence?
	local v = inst:GetAttribute(name)
	if typeof(v) == "ColorSequence" then
		return v
	end
	return nil
end

local function evaluateColorSequence(sequence: ColorSequence, alpha: number): Color3
	local keypoints = sequence.Keypoints
	if #keypoints == 0 then
		return Color3.new(1, 1, 1)
	end
	if alpha <= keypoints[1].Time then
		return keypoints[1].Value
	end
	for i = 2, #keypoints do
		local prev = keypoints[i - 1]
		local current = keypoints[i]
		if alpha <= current.Time then
			local span = current.Time - prev.Time
			if span <= 0 then
				return current.Value
			end
			local t = (alpha - prev.Time) / span
			return prev.Value:Lerp(current.Value, t)
		end
	end
	return keypoints[#keypoints].Value
end

local function runTween(durationSec: number, easePower: number, step: (number) -> ())
	if durationSec <= 0 then
		step(1)
		return
	end
	local startClock = os.clock()
	while true do
		local elapsed = os.clock() - startClock
		local alpha = math.clamp(elapsed / durationSec, 0, 1)
		local easedAlpha = alpha ^ math.max(0.01, easePower)
		step(easedAlpha)
		if alpha >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

local function runHomingTween(
	durationSec: number,
	getCurrentPosition: () -> Vector3,
	getCenterPosition: () -> Vector3,
	applyPosition: (Vector3) -> ()
)
	if durationSec <= 0 then
		applyPosition(getCenterPosition())
		return
	end
	local startClock = os.clock()
	local lastClock = startClock
	while true do
		local now = os.clock()
		local elapsed = now - startClock
		local dt = math.max(0, now - lastClock)
		lastClock = now
		local alpha = math.clamp(elapsed / durationSec, 0, 1)
		local stepAlpha = math.clamp(dt / durationSec, 0.02, 1)
		local currentPos = getCurrentPosition()
		local centerPos = getCenterPosition()
		local homedPos = currentPos:Lerp(centerPos, stepAlpha)
		local finalPos = homedPos:Lerp(centerPos, alpha)
		applyPosition(finalPos)
		if alpha >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

local function collectModelTrails(model: Model): { Trail }
	local trails = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Trail") then
			table.insert(trails, descendant)
		end
	end
	return trails
end

local function getTrailModels(): { Model }
	local out: { Model } = {}
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("Model") and inst.Name == MODEL_NAME then
			table.insert(out, inst)
		end
	end
	return out
end

local function getMoverObject(model: Model): Instance?
	for _, tagged in CollectionService:GetTagged(MOVER_OBJECT_TAG) do
		if tagged:IsDescendantOf(model) and (tagged:IsA("BasePart") or tagged:IsA("Model") or tagged:IsA("Attachment")) then
			return tagged
		end
	end
	return nil
end

local function getMoverFollower(model: Model): Instance?
	for _, tagged in CollectionService:GetTagged(MOVER_FOLLOWER_PART_TAG) do
		if tagged:IsDescendantOf(model) and (tagged:IsA("BasePart") or tagged:IsA("Model")) then
			return tagged
		end
	end
	return nil
end

local function clonePivot(inst: Instance, targetCF: CFrame)
	if inst:IsA("Model") then
		(inst :: Model):PivotTo(targetCF)
	elseif inst:IsA("BasePart") then
		(inst :: BasePart).CFrame = targetCF
	end
end

local function getCrossPlaneRotationOffset(): CFrame
	if EMIT_CROSS_PLANE_AXIS == "Y" then
		return CFrame.Angles(0, math.rad(EMIT_CROSS_PLANE_X_DEG), 0)
	elseif EMIT_CROSS_PLANE_AXIS == "Z" then
		return CFrame.Angles(0, 0, math.rad(EMIT_CROSS_PLANE_X_DEG))
	end
	return CFrame.Angles(math.rad(EMIT_CROSS_PLANE_X_DEG), 0, 0)
end

local function getOrbitCenter(centerInst: Instance?): Vector3?
	if centerInst then
		if centerInst:IsA("Attachment") then
			return centerInst.WorldPosition
		end
		if centerInst:IsA("BasePart") then
			return centerInst.Position
		end
		if centerInst:IsA("Model") then
			return centerInst:GetPivot().Position
		end
	end
	return nil
end

local function isTargetFollowEnabled(model: Model): boolean
	local target = model:GetAttribute("Target")
	if typeof(target) == "boolean" then
		return target
	end
	if typeof(target) ~= "string" then
		return false
	end
	local normalized = string.lower(string.gsub(target, "^%s*(.-)%s*$", "%1"))
	return normalized == "hrp"
		or normalized == "humanoidrootpart"
		or normalized == "character"
		or normalized == "self"
		or normalized == "player"
end

local function collectPartData(model: Model, centerInst: Instance?): { PartData }
	local out: { PartData } = {}
	local seen: { [Attachment]: boolean } = {}

	-- Primary source: attachments referenced by Trail objects.
	for _, inst in model:GetDescendants() do
		if inst:IsA("Trail") then
			local a0 = inst.Attachment0
			local a1 = inst.Attachment1
			if a0 and not seen[a0] and (not centerInst or a0 ~= centerInst) then
				seen[a0] = true
				table.insert(out, {
					attachment = a0,
					trails = {},
					originalCFrame = a0.CFrame,
				})
			end
			if a1 and not seen[a1] and (not centerInst or a1 ~= centerInst) then
				seen[a1] = true
				table.insert(out, {
					attachment = a1,
					trails = {},
					originalCFrame = a1.CFrame,
				})
			end
		end
	end

	-- Fallback: tagged mover attachments, if not already collected.
	for _, moverTag in MOVER_ATTACHMENT_TAGS do
		for _, tagged in CollectionService:GetTagged(moverTag) do
			if tagged:IsDescendantOf(model) and tagged:IsA("Attachment") and not seen[tagged] then
				if not centerInst or tagged ~= centerInst then
					seen[tagged] = true
					table.insert(out, {
						attachment = tagged,
						trails = {},
						originalCFrame = tagged.CFrame,
					})
				end
			end
		end
	end

	return out
end
local function getMaxTrailLifetime(parts: { PartData }): number
	local maxLifetime = 0
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("Trail") then
			local a0 = inst.Attachment0
			local a1 = inst.Attachment1
			for _, pd in parts do
				if a0 == pd.attachment or a1 == pd.attachment then
					maxLifetime = math.max(maxLifetime, inst.Lifetime)
					break
				end
			end
		end
	end
	return if maxLifetime > 0 then maxLifetime else 0.1
end

local function setTrailsEnabled(parts: { PartData }, enabled: boolean)
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("Trail") then
			local a0 = inst.Attachment0
			local a1 = inst.Attachment1
			for _, pd in parts do
				if a0 == pd.attachment or a1 == pd.attachment then
					inst.Enabled = enabled
					break
				end
			end
		end
	end
end

local function playSpiralForModel(model: Model)
	local hasModelLock = false
	if not EMIT_CLONE_MODE then
		if activeModels[model] then
			return
		end
		activeModels[model] = true
		hasModelLock = true
	end

	local function releaseModelLock()
		if hasModelLock then
			activeModels[model] = nil
			hasModelLock = false
		end
	end

	-- Cloud/RS trail templates need TrailBeam + Trails only; stamp orbit movers at play.
	-- Lazy require so a missing/unsynced helper cannot break TaggedVfxOrchestrator registration / card spawn.
	pcall(function()
		local TrailOrbitEnsure = require(script.Parent:FindFirstChild("TrailOrbitEnsure") :: ModuleScript)
		TrailOrbitEnsure.ensureOnClone(model)
	end)

	-- Per-model attribute config overrides (fallback to script defaults).
	local startRadius = readNumberAttribute(model, "StartRadius", START_RADIUS)
	local endRadius = readNumberAttribute(model, "EndRadius", END_RADIUS)
	local height = readNumberAttribute(model, "Height", HEIGHT)
	local revolutions = readNumberAttribute(model, "Revolutions", REVOLUTIONS)
	local taperPower = readNumberAttribute(model, "TaperPower", TAPER_POWER)
	local leanToCenter = readBoolAttribute(model, "LeanToCenter", LEAN_TO_CENTER)
	local followPathTangent = readBoolAttribute(model, "FollowPathTangent", FOLLOW_PATH_TANGENT)
	local localSpaceOffset = readVector3Attribute(model, "LocalSpaceOffset", Vector3.zero)
	local localSpaceRotationDeg = readVector3Attribute(model, "LocalSpaceRotationDeg", Vector3.zero)
	local randomYawRad = math.rad(math.random(0, 359))
	local localSpaceRotation = CFrame.Angles(
		math.rad(localSpaceRotationDeg.X),
		math.rad(localSpaceRotationDeg.Y) + randomYawRad,
		math.rad(localSpaceRotationDeg.Z)
	)
	-- Heal behavior uses classic reset flow after trajectory ends.
	local resetAfterPlay = readBoolAttribute(model, "ResetAfterPlay", true)
	local speed = math.max(0.001, readNumberAttribute(model, "Speed", 1))
	local durationSec = DURATION_SEC / speed
	local returnDurationSec = math.max(0, readNumberAttribute(model, "ReturnDurationSec", RETURN_DURATION_SEC)) / speed
	local returnEasePower = math.max(0.01, readNumberAttribute(model, "ReturnEasePower", RETURN_EASE_POWER))
	local returnTargetModeRaw = model:GetAttribute("ReturnTargetMode")
	local returnTargetMode = if typeof(returnTargetModeRaw) == "string" and returnTargetModeRaw ~= ""
		then string.lower(returnTargetModeRaw)
		else string.lower(RETURN_TARGET_MODE)
	local emitBurstCount = math.max(1, math.floor(readNumberAttribute(model, "EmitBurstCount", EMIT_BURST_COUNT)))
	local emitBurstStepSec = math.max(0, readNumberAttribute(model, "EmitBurstStepSec", EMIT_BURST_STEP_SEC))
	local clockwise = readBoolAttribute(model, "Clockwise", true)
	local counterClockwise = readBoolAttribute(model, "CounterClockwise", false)
	local directionSign = if counterClockwise then -1 elseif clockwise then 1 else -1
	local colorOverTimeSequence = readColorSequenceAttribute(model, "ColorOverTimeSequence")
		or readColorSequenceAttribute(model, "ColorSequence")
	local modelTrails = collectModelTrails(model)

	local function applyColor(trajectoryAlpha: number)
		if not colorOverTimeSequence then
			return
		end
		if #modelTrails == 0 then
			return
		end
		local color = evaluateColorSequence(colorOverTimeSequence, math.clamp(trajectoryAlpha, 0, 1))
		local colorSeq = ColorSequence.new(color)
		for _, trail in modelTrails do
			trail.Color = colorSeq
		end
	end

	-- Simple rule: spawned profile container pivot is the orbit center.
	-- When Target follow is enabled, center is recomputed from parent-local space each frame.
	local centerStart = model:GetPivot().Position
	local followTargetEnabled = isTargetFollowEnabled(model)
	local useParentLocalSpace = readBoolAttribute(model, "UseParentLocalSpace", followTargetEnabled)
	local followParent = model.Parent
	local followAnchorStart = getOrbitCenter(followParent)
	local centerLocalOffset = if followTargetEnabled and followAnchorStart then centerStart - followAnchorStart else Vector3.zero

	local function getCurrentCenter(): Vector3
		if followTargetEnabled and followParent then
			local anchorNow = getOrbitCenter(followParent)
			if anchorNow then
				return anchorNow + centerLocalOffset
			end
		end
		return centerStart
	end

	local function getCurrentOrbitFrame(center: Vector3): CFrame
		if useParentLocalSpace and followParent then
			if followParent:IsA("Attachment") then
				return CFrame.new(center) * followParent.WorldCFrame.Rotation * localSpaceRotation
			elseif followParent:IsA("BasePart") then
				return CFrame.new(center) * followParent.CFrame.Rotation * localSpaceRotation
			elseif followParent:IsA("Model") then
				return CFrame.new(center) * followParent:GetPivot().Rotation * localSpaceRotation
			end
		end
		return CFrame.new(center) * localSpaceRotation
	end

	local function getOrbitWorldPosAndTangent(angle: number, radius: number, y: number): (Vector3, Vector3, Vector3)
		local center = getCurrentCenter()
		local orbitFrame = getCurrentOrbitFrame(center)
		local localPos = localSpaceOffset + Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius)
		local localTangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		local worldPos = orbitFrame:PointToWorldSpace(localPos)
		local worldTangent = orbitFrame:VectorToWorldSpace(localTangent)
		if worldTangent.Magnitude <= 1e-5 then
			worldTangent = orbitFrame.LookVector
		end
		return worldPos, worldTangent.Unit, orbitFrame.UpVector
	end

	-- TEMP PREVIEW BLOCK (remove later):
	-- Animate whole object (TrailBeam) so everything inside it moves together.
	local moverObject = getMoverObject(model)
	if moverObject then
		if EMIT_CLONE_MODE then
			local pendingBurstClones = 0
			local allBurstsDone = Instance.new("BindableEvent")

			for burstIndex = 1, emitBurstCount do
				pendingBurstClones += 1
				task.spawn(function()
					local clone = moverObject:Clone()
					clone.Name = moverObject.Name .. "_Emit"
					clone.Parent = moverObject.Parent

					local cloneRoot: Instance = clone
					local cloneFollowerParts: { FollowerPartData } = {}
					local cloneAttachmentStartWorldPos: Vector3? = nil
					local cloneAttachmentBaseRotation = CFrame.new()
					if clone:IsA("Attachment") then
						local cloneAttachment = clone :: Attachment
						cloneAttachmentStartWorldPos = cloneAttachment.WorldPosition
						for _, d in cloneAttachment:GetDescendants() do
							if d:IsA("BasePart") then
								table.insert(cloneFollowerParts, {
									part = d,
									originalCF = d.CFrame,
									localToMover = nil,
								})
							end
						end
						if #cloneFollowerParts == 0 then
							warn("[TrailSpiralPreview] Clone emitter has Attachment mover but no descendant BasePart.")
							clone:Destroy()
							return
						end
						-- Build a stable mover frame from attachment world position + first follower rotation.
						cloneAttachmentBaseRotation = cloneFollowerParts[1].originalCF.Rotation
						local moverStartCF =
							CFrame.new(cloneAttachmentStartWorldPos or cloneFollowerParts[1].originalCF.Position) * cloneAttachmentBaseRotation
						for _, fp in cloneFollowerParts do
							fp.localToMover = moverStartCF:ToObjectSpace(fp.originalCF)
						end
					end

					local cloneStartCF = if cloneRoot:IsA("Model") then (cloneRoot :: Model):GetPivot() else (cloneRoot :: BasePart).CFrame
					local cloneStartPos = cloneStartCF.Position
					local cloneRotation = cloneStartCF.Rotation
					local emissionRotationOffset = CFrame.new()
					if EMIT_USE_CROSS_PLANE and burstIndex % 2 == 0 then
						emissionRotationOffset = getCrossPlaneRotationOffset()
					end

					local startTime = os.clock()
					while true do
						local elapsed = os.clock() - startTime
						local t = math.clamp(elapsed / durationSec, 0, 1)
						local taperT = t ^ taperPower
						local radius = startRadius + (endRadius - startRadius) * taperT
						local y = height * t
						local angle = directionSign * revolutions * TAU * t
						local pos = select(1, getOrbitWorldPosAndTangent(angle, radius, y))
						applyColor(t)
						if clone:IsA("Attachment") then
							local startWorldPos = cloneAttachmentStartWorldPos or pos
							local orbitOffset = pos - startWorldPos
							local rotatedMoverCF =
								CFrame.new(startWorldPos + orbitOffset) * cloneAttachmentBaseRotation * emissionRotationOffset
							for _, fp in cloneFollowerParts do
								local localCF = fp.localToMover or CFrame.new()
								fp.part.CFrame = rotatedMoverCF * localCF
							end
						else
							local offset = pos - cloneStartPos
							local targetCF = CFrame.new(cloneStartPos + offset) * cloneRotation * emissionRotationOffset
							clonePivot(cloneRoot, targetCF)
						end

						if t >= 1 then
							break
						end
						RunService.RenderStepped:Wait()
					end

					task.delay(DESTROY_DELAY_AFTER_END_SEC, function()
						if clone and clone.Parent then
							clone:Destroy()
						end

						pendingBurstClones -= 1
						if pendingBurstClones <= 0 then
							allBurstsDone:Fire()
						end
					end)
				end)

				if burstIndex < emitBurstCount then
					task.wait(emitBurstStepSec)
				end
			end

			if pendingBurstClones > 0 then
				allBurstsDone.Event:Wait()
			end
			allBurstsDone:Destroy()
			return
		end

		local follower = getMoverFollower(model)
		local fallbackFollowerParts: { FollowerPartData } = {}
		local originalCF: CFrame
		local originalRotation: CFrame

		if moverObject:IsA("Model") then
			originalCF = moverObject:GetPivot()
			originalRotation = originalCF.Rotation
		elseif moverObject:IsA("BasePart") then
			originalCF = moverObject.CFrame
			originalRotation = originalCF.Rotation
		else
			-- Attachment mover: move follower object by attachment world offset.
			if not follower then
				local moverAttachment = moverObject :: Attachment
				for _, d in moverAttachment:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(fallbackFollowerParts, {
							part = d,
							originalCF = d.CFrame,
						})
					end
				end
			end

			if not follower and #fallbackFollowerParts == 0 then
				warn(
					"[TrailSpiralPreview] Mover is Attachment but no follower found. Set tag '"
						.. MOVER_FOLLOWER_PART_TAG
						.. "' on follower or parent parts under mover."
				)
				releaseModelLock()
				return
			end
			if follower then
				originalCF = if follower:IsA("Model") then follower:GetPivot() else (follower :: BasePart).CFrame
				originalRotation = originalCF.Rotation
			else
				originalCF = fallbackFollowerParts[1].originalCF
				originalRotation = originalCF.Rotation
			end
		end

		local attachmentStartWorldPos: Vector3? = nil
		if moverObject:IsA("Attachment") then
			attachmentStartWorldPos = (moverObject :: Attachment).WorldPosition
		end

		local startTime = os.clock()
		while true do
			local elapsed = os.clock() - startTime
			local t = math.clamp(elapsed / durationSec, 0, 1)
			local taperT = t ^ taperPower
			local radius = startRadius + (endRadius - startRadius) * taperT
			local y = height * t
			local angle = directionSign * revolutions * TAU * t
			local center = getCurrentCenter()
			local orbitFrame = getCurrentOrbitFrame(center)
			local pos = select(1, getOrbitWorldPosAndTangent(angle, radius, y))
			local targetCF = CFrame.new(pos) * orbitFrame.Rotation * originalRotation
			applyColor(t)

			if moverObject:IsA("Model") then
				moverObject:PivotTo(targetCF)
			elseif moverObject:IsA("BasePart") then
				(moverObject :: BasePart).CFrame = targetCF
			else
				local moverAttachment = moverObject :: Attachment
				local targetPos = targetCF.Position
				local startWorldPos = attachmentStartWorldPos or moverAttachment.WorldPosition
				local orbitOffset = targetPos - startWorldPos
				if follower then
					if follower:IsA("Model") then
						follower:PivotTo(originalCF + orbitOffset)
					else
						(follower :: BasePart).CFrame = originalCF + orbitOffset
					end
				else
					for _, fp in fallbackFollowerParts do
						fp.part.CFrame = fp.originalCF + orbitOffset
					end
				end
			end

			if t >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end

		if resetAfterPlay then
			if moverObject:IsA("Model") then
				if returnTargetMode == "center" then
					runHomingTween(returnDurationSec, function()
						return moverObject:GetPivot().Position
					end, getCurrentCenter, function(newPos)
						local currentCF = moverObject:GetPivot()
						moverObject:PivotTo(CFrame.new(newPos) * currentCF.Rotation)
					end)
				else
					local startCF = moverObject:GetPivot()
					runTween(returnDurationSec, returnEasePower, function(alpha)
						moverObject:PivotTo(startCF:Lerp(originalCF, alpha))
					end)
				end
			elseif moverObject:IsA("BasePart") then
				local moverPart = moverObject :: BasePart
				if returnTargetMode == "center" then
					runHomingTween(returnDurationSec, function()
						return moverPart.Position
					end, getCurrentCenter, function(newPos)
						moverPart.CFrame = CFrame.new(newPos) * moverPart.CFrame.Rotation
					end)
				else
					local startCF = moverPart.CFrame
					runTween(returnDurationSec, returnEasePower, function(alpha)
						moverPart.CFrame = startCF:Lerp(originalCF, alpha)
					end)
				end
			elseif follower then
				if follower:IsA("Model") then
					local followerModel = follower :: Model
					if returnTargetMode == "center" then
						runHomingTween(returnDurationSec, function()
							return followerModel:GetPivot().Position
						end, getCurrentCenter, function(newPos)
							local currentCF = followerModel:GetPivot()
							followerModel:PivotTo(CFrame.new(newPos) * currentCF.Rotation)
						end)
					else
						local startCF = followerModel:GetPivot()
						runTween(returnDurationSec, returnEasePower, function(alpha)
							followerModel:PivotTo(startCF:Lerp(originalCF, alpha))
						end)
					end
				else
					local followerPart = follower :: BasePart
					if returnTargetMode == "center" then
						runHomingTween(returnDurationSec, function()
							return followerPart.Position
						end, getCurrentCenter, function(newPos)
							followerPart.CFrame = CFrame.new(newPos) * followerPart.CFrame.Rotation
						end)
					else
						local startCF = followerPart.CFrame
						runTween(returnDurationSec, returnEasePower, function(alpha)
							followerPart.CFrame = startCF:Lerp(originalCF, alpha)
						end)
					end
				end
			else
				local returnTracks = {}
				for _, fp in fallbackFollowerParts do
					table.insert(returnTracks, {
						part = fp.part,
						startCF = fp.part.CFrame,
						goalCF = fp.originalCF,
					})
				end
				if returnTargetMode == "center" then
					runHomingTween(returnDurationSec, getCurrentCenter, getCurrentCenter, function(centerPos)
						for _, track in returnTracks do
							track.part.CFrame = CFrame.new(centerPos) * track.part.CFrame.Rotation
						end
					end)
				else
					runTween(returnDurationSec, returnEasePower, function(alpha)
						for _, track in returnTracks do
							track.part.CFrame = track.startCF:Lerp(track.goalCF, alpha)
						end
					end)
				end
			end
		end
		releaseModelLock()
		return
	end

	-- TEMP PREVIEW BLOCK (remove later):
	-- Animate parts tagged `orbit` directly with smoothed rotation.
	if TEMP_USE_TAGGED_ORBIT then
		local taggedRaw = CollectionService:GetTagged(TEMP_ORBIT_TAG)
		local taggedParts: { TaggedPartData } = {}
		local taggedAttachments: { TaggedAttachmentData } = {}
		for i, inst in ipairs(taggedRaw) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(model) then
				table.insert(taggedParts, {
					part = inst,
					originalCF = inst.CFrame,
					phaseOffset = ((i - 1) / math.max(1, #taggedRaw)) * TAU,
				})
			elseif inst:IsA("Attachment") and inst:IsDescendantOf(model) then
				table.insert(taggedAttachments, {
					attachment = inst,
					originalCFrame = inst.CFrame,
					phaseOffset = ((i - 1) / math.max(1, #taggedRaw)) * TAU,
				})
			end
		end

		if #taggedParts > 0 or #taggedAttachments > 0 then
			local startTime = os.clock()
			while true do
				local elapsed = os.clock() - startTime
				local t = math.clamp(elapsed / durationSec, 0, 1)
				local taperT = t ^ taperPower
				local radius = startRadius + (endRadius - startRadius) * taperT
				local y = height * t
				local baseAngle = directionSign * revolutions * TAU * t
				local center = getCurrentCenter()
				applyColor(t)

				for _, pd in taggedParts do
					local angle = baseAngle + pd.phaseOffset
					local pos, tangent, up = getOrbitWorldPosAndTangent(angle, radius, y)

					if TEMP_FOLLOW_PATH_TANGENT then
						pd.part.CFrame = CFrame.lookAt(pos, pos + tangent, up) * TEMP_FORWARD_ROTATION_OFFSET
					else
						-- Orbit-only mode (no self-spin), keep original orientation.
						pd.part.CFrame = CFrame.new(pos) * pd.originalCF.Rotation
					end
				end
				for _, ad in taggedAttachments do
					local angle = baseAngle + ad.phaseOffset
					local pos, tangent, up = getOrbitWorldPosAndTangent(angle, radius, y)
					local parentPart = ad.attachment.Parent
					if parentPart and parentPart:IsA("BasePart") then
						local parentCF = parentPart.CFrame
						local localPos = parentCF:PointToObjectSpace(pos)

						if TEMP_FOLLOW_PATH_TANGENT then
							local worldCF = CFrame.lookAt(pos, pos + tangent, up) * TEMP_FORWARD_ROTATION_OFFSET
							ad.attachment.CFrame = parentCF:ToObjectSpace(worldCF)
						else
							ad.attachment.CFrame = CFrame.new(localPos) * ad.originalCFrame.Rotation
						end
					end
				end

				if t >= 1 then
					break
				end
				RunService.RenderStepped:Wait()
			end

			if resetAfterPlay then
				local taggedPartTracks = {}
				for _, pd in taggedParts do
					table.insert(taggedPartTracks, {
						part = pd.part,
						startCF = pd.part.CFrame,
						goalCF = pd.originalCF,
					})
				end
				local taggedAttachmentTracks = {}
				for _, ad in taggedAttachments do
					table.insert(taggedAttachmentTracks, {
						attachment = ad.attachment,
						startCF = ad.attachment.CFrame,
						goalCF = ad.originalCFrame,
					})
				end
				if returnTargetMode == "center" then
					runHomingTween(returnDurationSec, getCurrentCenter, getCurrentCenter, function(centerPos)
						for _, track in taggedPartTracks do
							track.part.CFrame = CFrame.new(centerPos) * track.part.CFrame.Rotation
						end
						for _, track in taggedAttachmentTracks do
							local parentPart = track.attachment.Parent
							if parentPart and parentPart:IsA("BasePart") then
								local localPos = parentPart.CFrame:PointToObjectSpace(centerPos)
								track.attachment.CFrame = CFrame.new(localPos) * track.attachment.CFrame.Rotation
							end
						end
					end)
				else
					runTween(returnDurationSec, returnEasePower, function(alpha)
						for _, track in taggedPartTracks do
							track.part.CFrame = track.startCF:Lerp(track.goalCF, alpha)
						end
						for _, track in taggedAttachmentTracks do
							track.attachment.CFrame = track.startCF:Lerp(track.goalCF, alpha)
						end
					end)
				end
			end
			releaseModelLock()
			return
		end

		warn("[TrailSpiralPreview] No tagged orbit movers found in model. Tag a BasePart or Attachment with '" .. TEMP_ORBIT_TAG .. "'.")
	end

	local parts = collectPartData(model, nil)
	if #parts == 0 then
		warn("[TrailSpiralPreview] No movable Attachment-with-Trail found in", model:GetFullName())
		return
	end

	dlog("Playing with", #parts, "parts")

	local trailLifetime = getMaxTrailLifetime(parts)
	setTrailsEnabled(parts, true)

	local startTime = os.clock()
	while true do
		local elapsed = os.clock() - startTime
		local t = math.clamp(elapsed / durationSec, 0, 1)

		local taperT = t ^ taperPower
		local radius = startRadius + (endRadius - startRadius) * taperT
		local y = height * t
		local baseAngle = directionSign * revolutions * TAU * t
		local center = getCurrentCenter()
		applyColor(t)

		for i, pd in ipairs(parts) do
			local phaseOffset = ((i - 1) / #parts) * TAU
			local angle = baseAngle + phaseOffset

			local pos, tangent, up = getOrbitWorldPosAndTangent(angle, radius, y)

			local parentPart = pd.attachment.Parent
			if parentPart and parentPart:IsA("BasePart") then
				local parentCF = parentPart.CFrame
				local localPos = parentCF:PointToObjectSpace(pos)

				if followPathTangent then
					local worldCF = CFrame.lookAt(pos, pos + tangent, up)
					pd.attachment.CFrame = parentCF:ToObjectSpace(worldCF)
				elseif leanToCenter then
					local lookTarget = Vector3.new(center.X, pos.Y, center.Z)
					local worldCF = CFrame.lookAt(pos, lookTarget)
					pd.attachment.CFrame = parentCF:ToObjectSpace(worldCF)
				else
					-- Keep original orientation so it orbits instead of spinning.
					pd.attachment.CFrame = CFrame.new(localPos) * pd.originalCFrame.Rotation
				end
			end
		end

		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end

	-- Let trails finish rendering.
	task.wait(trailLifetime)
	setTrailsEnabled(parts, false)

	-- Restore original states for repeatable preview.
	if resetAfterPlay then
		local partReturnTracks = {}
		for _, pd in parts do
			table.insert(partReturnTracks, {
				attachment = pd.attachment,
				startCF = pd.attachment.CFrame,
				goalCF = pd.originalCFrame,
			})
		end
		if returnTargetMode == "center" then
			runHomingTween(returnDurationSec, getCurrentCenter, getCurrentCenter, function(centerPos)
				for _, track in partReturnTracks do
					local parentPart = track.attachment.Parent
					if parentPart and parentPart:IsA("BasePart") then
						local localPos = parentPart.CFrame:PointToObjectSpace(centerPos)
						track.attachment.CFrame = CFrame.new(localPos) * track.attachment.CFrame.Rotation
					end
				end
			end)
		else
			runTween(returnDurationSec, returnEasePower, function(alpha)
				for _, track in partReturnTracks do
					track.attachment.CFrame = track.startCF:Lerp(track.goalCF, alpha)
				end
			end)
		end
	end

	releaseModelLock()
	dlog("Done")
end

local function playSpiral()
	local models = getTrailModels()
	if #models == 0 then
		warn("[TrailSpiralPreview] Missing model(s):", MODEL_NAME)
		return
	end

	for _, model in models do
		playSpiralForModel(model)
	end
end

local TrailSpiral = {}

function TrailSpiral.play(payload: any?)
	if typeof(payload) == "table" then
		local model = payload.model
		if model and model:IsA("Model") then
			playSpiralForModel(model)
			return
		end
	end
	playSpiral()
end

function TrailSpiral.playForModel(model: Model)
	playSpiralForModel(model)
end

function TrailSpiral.playAll()
	playSpiral()
end

return TrailSpiral

