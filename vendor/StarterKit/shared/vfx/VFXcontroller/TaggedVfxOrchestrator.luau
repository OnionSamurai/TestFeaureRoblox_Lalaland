--!strict

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("vfx"):WaitForChild("VfxAnchorConfig"))
local TargetResolver = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TargetResolver"))
local VfxSourceResolver = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSourceResolver"))
local VfxHealParticlePrune = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxHealParticlePrune"))
local VfxSpawnDebug = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSpawnDebug"))
local VfxStyle = require(Shared:WaitForChild("vfx"):WaitForChild("VfxStyle"))
local VfxStyleApply = require(Shared:WaitForChild("vfx"):WaitForChild("VfxStyleApply"))
local TaggedTrailSpiralOrchestrator = require(
	Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TaggedTrailSpiralOrchestrator")
)

local function applyWorldCFrame(root: Instance, targetCF: CFrame)
	if root:IsA("Model") then
		root:PivotTo(targetCF)
		return
	end
	if root:IsA("BasePart") then
		root.CFrame = targetCF
		return
	end
	-- Heal cloud root is a Folder — PivotTo does not exist; shift top-level parts.
	local currentPos = VfxSpawnDebug.positionOf(root)
	if currentPos then
		VfxSpawnDebug.offsetHierarchyByDelta(root, targetCF.Position - currentPos)
	end
end

type Payload = {
	tagName: string?,
	sourcePath: string?,
	spawnCFrame: CFrame?,
	preferResolvedTarget: boolean?,
	playDelay: number?,
	includeTrail: boolean?,
	trailTagName: string?,
	trailSourcePath: string?,
	parentToCompanion: boolean?,
	resolvedCompanionId: string?,
	resolvedAllyUserId: number?,
	vfxStyle: VfxStyle.VfxStyle?,
}

local DEFAULT_TAG_NAME = "VFXset"
local EMIT_COUNT_ATTR = "EmitCount"
local EMIT_DELAY_ATTR = "EmitDelay"
local EMIT_DURATION_ATTR = "EmitDuration"
local SOUND_DELAY_ATTR = "SoundDelay"
local SOUND_DURATION_ATTR = "SoundDuration"
local DEFAULT_EMIT_COUNT = 1
local DEFAULT_SOUND_DURATION = 0.25
local USE_BURST_MODE = true
local DEBUG_LOGS_ENABLED = false

local TaggedVfxOrchestrator = {}

local function getSourceRoots(payload: Payload?): { Instance }
	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME
	return VfxSourceResolver.getSourceRoots(if payload then payload.sourcePath else nil, tagName)
end

local function debugLog(...)
	if not DEBUG_LOGS_ENABLED then
		return
	end
	print("[TaggedVfxOrchestrator]", ...)
end

local function getNumericAttribute(instance: Instance, attrName: string): number?
	local value = instance:GetAttribute(attrName)
	if typeof(value) == "number" then
		return value
	end
	return nil
end

local function getAccumulatedNumeric(instance: Instance, root: Instance, attrName: string): number
	local totalDelay = 0
	local current: Instance? = instance

	while current and current ~= root.Parent do
		local delayValue = getNumericAttribute(current, attrName)
		if delayValue and delayValue > 0 then
			totalDelay += delayValue
		end
		current = current.Parent
	end

	return totalDelay
end

local function getInheritedNumeric(instance: Instance, root: Instance, attrName: string): number?
	local current: Instance? = instance

	while current and current ~= root.Parent do
		local value = getNumericAttribute(current, attrName)
		if value then
			return value
		end
		current = current.Parent
	end

	return nil
end

local function collectParticleEmitters(root: Instance): { ParticleEmitter }
	local emitters = {}

	if root:IsA("ParticleEmitter") then
		table.insert(emitters, root)
	end

	for _, descendant in root:GetDescendants() do
		if descendant:IsA("ParticleEmitter") then
			table.insert(emitters, descendant)
		end
	end

	return emitters
end

local function collectSounds(root: Instance): { Sound }
	local sounds = {}

	if root:IsA("Sound") then
		table.insert(sounds, root)
	end

	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Sound") then
			table.insert(sounds, descendant)
		end
	end

	return sounds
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

local function cloneIntoWorkspace(source: Instance, tagName: string, payload: Payload?): Instance?
	if not source.Archivable then
		warn("[TaggedVfxOrchestrator] Tagged source is not archivable:", source:GetFullName())
		return nil
	end

	local clone = source:Clone()
	removeTagRecursively(clone, tagName)

	-- Heal cloud: strip dual-orbit / TrailSpiralProfile from particle clone (trail path clones templates separately).
	local pruned = VfxHealParticlePrune.pruneTrailContentFromParticleClone(clone)
	VfxSpawnDebug.info("particlePrunedTrailContent", "Stripped trail content from particle clone", {
		removedCount = #pruned,
		removed = pruned,
	})

	-- Force deterministic delayed start: disable cloned emitters before parenting.
	for _, descendant in clone:GetDescendants() do
		if descendant:IsA("ParticleEmitter") then
			descendant.Enabled = false
		end
	end
	if clone:IsA("ParticleEmitter") then
		clone.Enabled = false
	end

	local preferResolvedTarget = payload and payload.preferResolvedTarget == true
	local followRoot = if preferResolvedTarget then nil else TargetResolver.resolveFollowRoot(source)
	local shouldFollow = (not preferResolvedTarget) and followRoot ~= nil and TargetResolver.shouldFollowTarget(source)
	local function resolveCompanionParent(): BasePart?
		if not (payload and payload.parentToCompanion == true) then
			return nil
		end
		local folder = Workspace:FindFirstChild(Config.CompanionFolderName)
		if not folder then
			return nil
		end
		local wantedEntityId = if payload and typeof(payload.resolvedCompanionId) == "string" and payload.resolvedCompanionId ~= ""
			then payload.resolvedCompanionId
			else nil
		for _, ch in folder:GetChildren() do
			if not ch:IsA("BasePart") then
				continue
			end
			local part = ch :: BasePart
			if not CollectionService:HasTag(part, Config.CompanionTag) then
				continue
			end
			local idAttr = part:GetAttribute(Config.CompanionIdAttr)
			local idStr = if typeof(idAttr) == "string" then idAttr elseif typeof(idAttr) == "number" then tostring(idAttr) else nil
			if wantedEntityId and idStr == wantedEntityId then
				return part
			end
		end
		return nil
	end
	local companionParent = resolveCompanionParent()
	-- Always Workspace (or companion). Parenting a Folder to HRP does not move descendant parts.
	if companionParent then
		clone.Parent = companionParent
	else
		clone.Parent = Workspace
	end
	local spawnCF = TargetResolver.resolveSpawnCFrame(
		source,
		payload and payload.spawnCFrame or nil,
		preferResolvedTarget
	)
	if not spawnCF and payload and payload.spawnCFrame then
		spawnCF = payload.spawnCFrame
	end
	if spawnCF then
		applyWorldCFrame(clone, spawnCF)
	else
		if source:IsA("Model") and clone:IsA("Model") then
			clone:PivotTo(source:GetPivot())
		elseif source:IsA("BasePart") and clone:IsA("BasePart") then
			clone.CFrame = source.CFrame
		end
	end

	if shouldFollow then
		local unanchored = VfxSpawnDebug.prepareCloneForHrpFollow(clone)
		VfxSpawnDebug.info("particleFollowPrep", "Prepared particle clone for HRP follow", {
			root = clone:GetFullName(),
			rootClass = clone.ClassName,
			unanchoredParts = unanchored,
			followRoot = if followRoot then followRoot:GetFullName() else nil,
		})
	end

	VfxSpawnDebug.logSpawnTree(clone, "particleSpawnTree", {
		shouldFollow = shouldFollow,
		preferResolvedTarget = preferResolvedTarget,
		spawnCFrame = VfxSpawnDebug.summarizeCFrame(spawnCF),
		source = VfxSpawnDebug.summarizeInstance(source),
	})

	local style = VfxStyle.normalize(payload and payload.vfxStyle)
	if style then
		VfxStyleApply.applyParticleRoot(clone, style)
	end

	return clone
end

local function bindRealtimeFollow(cloneRoot: Instance, source: Instance, payload: Payload?)
	if payload and payload.preferResolvedTarget == true then
		return
	end
	if not TargetResolver.shouldFollowTarget(source) then
		return
	end

	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if cloneRoot.Parent == nil then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			return
		end
		local followCF = TargetResolver.resolveSpawnCFrame(source, payload and payload.spawnCFrame or nil, false)
		if not followCF then
			local liveFollowRoot = TargetResolver.resolveFollowRoot(source)
			if not liveFollowRoot then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				return
			end
			followCF = liveFollowRoot.CFrame
		end
		applyWorldCFrame(cloneRoot, followCF)
	end)

	cloneRoot.Destroying:Connect(function()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)
end

local function playClone(cloneRoot: Instance, source: Instance, payload: Payload?)
	bindRealtimeFollow(cloneRoot, source, payload)
	local emitters = collectParticleEmitters(cloneRoot)
	local sounds = collectSounds(cloneRoot)
	if #emitters == 0 and #sounds == 0 then
		debugLog("No ParticleEmitter or Sound found under clone; destroying:", cloneRoot:GetFullName())
		cloneRoot:Destroy()
		return
	end
	debugLog("Preparing clone:", cloneRoot:GetFullName(), "emitters =", #emitters, "sounds =", #sounds)

	-- Emitters are already forced disabled in cloneIntoWorkspace before parenting.

	local maxDestroyTime = 0
	local maxLifetimeTail = 0
	local basePlayDelay = math.max(0, if payload and payload.playDelay then payload.playDelay else 0)

	for _, emitter in emitters do
		local emitCount = math.max(1, math.floor(getInheritedNumeric(emitter, cloneRoot, EMIT_COUNT_ATTR) or 1))
		local emitDelay = basePlayDelay + math.max(0, getAccumulatedNumeric(emitter, cloneRoot, EMIT_DELAY_ATTR))
		local lifetime = emitter.Lifetime
		local lifetimeTail = math.max(lifetime.Min, lifetime.Max)
		local emitDuration = math.max(0, getInheritedNumeric(emitter, cloneRoot, EMIT_DURATION_ATTR) or lifetimeTail)
		local destroyAt = emitDelay + emitDuration
		debugLog(
			"Emitter schedule:",
			emitter:GetFullName(),
			"EmitCount=",
			emitCount,
			"EmitDelay=",
			emitDelay,
			"EmitDuration=",
			emitDuration,
			"LifetimeMax=",
			lifetimeTail
		)

		maxDestroyTime = math.max(maxDestroyTime, destroyAt)
		maxLifetimeTail = math.max(maxLifetimeTail, lifetimeTail)

		task.delay(emitDelay, function()
			if emitter.Parent == nil then
				debugLog("Skipped emit; emitter missing parent at runtime:", emitter.Name, "emitAt=", emitDelay)
				return
			end

			if USE_BURST_MODE then
				-- Hybrid burst: keep emitter enabled for duration so Rate contributes,
				-- and also trigger immediate burst count.
				emitter.Enabled = true
				emitter:Emit(emitCount)
				debugLog("Emitter hybrid burst started:", emitter:GetFullName(), "count=", emitCount, "at t+", emitDelay)
				return
			end

			emitter.Enabled = true
			debugLog("Emitter enabled:", emitter:GetFullName(), "at t+", emitDelay)
		end)

		task.delay(destroyAt, function()
			if emitter.Parent ~= nil then
				emitter.Enabled = false
				debugLog("Emitter disabled:", emitter:GetFullName(), "at t+", destroyAt)
			else
				debugLog("Skipped disable; emitter already removed:", emitter.Name, "disableAt=", destroyAt)
			end
		end)

	end

	for _, sound in sounds do
		local emitStyleDelay = getAccumulatedNumeric(sound, cloneRoot, EMIT_DELAY_ATTR)
		local soundSpecificDelay = getAccumulatedNumeric(sound, cloneRoot, SOUND_DELAY_ATTR)
		local soundDelay = basePlayDelay + math.max(0, emitStyleDelay + soundSpecificDelay)
		local configuredDuration = getInheritedNumeric(sound, cloneRoot, SOUND_DURATION_ATTR)
		local soundDuration = math.max(
			0,
			configuredDuration or (if sound.TimeLength > 0 then sound.TimeLength else DEFAULT_SOUND_DURATION)
		)
		local soundStopAt = soundDelay + soundDuration
		maxDestroyTime = math.max(maxDestroyTime, soundStopAt)

		debugLog(
			"Sound schedule:",
			sound:GetFullName(),
			"Delay=",
			soundDelay,
			"Duration=",
			soundDuration,
			"StopAt=",
			soundStopAt
		)

		task.delay(soundDelay, function()
			if sound.Parent == nil then
				debugLog("Skipped sound play; sound missing parent:", sound.Name, "playAt=", soundDelay)
				return
			end
			sound.TimePosition = 0
			sound:Play()
			debugLog("Sound played:", sound:GetFullName(), "at t+", soundDelay)
		end)

		task.delay(soundStopAt, function()
			if sound.Parent ~= nil and sound.Playing then
				sound:Stop()
				debugLog("Sound stopped:", sound:GetFullName(), "at t+", soundStopAt)
			end
		end)
	end

	-- Keep clone alive a little longer so particle Lifetime can finish naturally.
	task.delay(maxDestroyTime + maxLifetimeTail + 0.05, function()
		if cloneRoot.Parent ~= nil then
			debugLog("Destroying clone after schedule complete:", cloneRoot:GetFullName())
			cloneRoot:Destroy()
		else
			debugLog("Clone already removed before scheduled destroy:", cloneRoot.Name)
		end
	end)
end

function TaggedVfxOrchestrator.play(payload: Payload?)
	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME
	local sourceRoots = getSourceRoots(payload)
	local style = VfxStyle.normalize(payload and payload.vfxStyle)
	debugLog("Play invoked:", "tag =", tagName, "source count =", #sourceRoots)

	for _, tagged in sourceRoots do
		-- EmitCount on tagged root = whole VFX system burst copies; style.count overrides.
		local assetCount = math.max(1, math.floor(getNumericAttribute(tagged, EMIT_COUNT_ATTR) or DEFAULT_EMIT_COUNT))
		local emitCount = VfxStyleApply.resolveBurstCount(style, assetCount)
		debugLog("Tagged source schedule:", tagged:GetFullName(), "spawn copies =", emitCount)
		for _ = 1, emitCount do
			local clone = cloneIntoWorkspace(tagged, tagName, payload)
			if clone then
				playClone(clone, tagged, payload)
			else
				debugLog("Clone failed for tagged source:", tagged:GetFullName())
			end
		end
	end

	-- Optional orchestrator fan-out so one call can coordinate particle + trail.
	if payload and payload.includeTrail == true then
		TaggedTrailSpiralOrchestrator.play({
			tagName = payload.trailTagName or payload.tagName,
			sourcePath = payload.trailSourcePath or payload.sourcePath,
			spawnCFrame = payload.spawnCFrame,
			preferResolvedTarget = payload.preferResolvedTarget,
			vfxStyle = style,
		})
	end
end

return TaggedVfxOrchestrator
