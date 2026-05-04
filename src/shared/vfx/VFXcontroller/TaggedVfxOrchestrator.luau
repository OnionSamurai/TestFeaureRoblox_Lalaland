--!strict

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TargetResolver = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TargetResolver"))
local TaggedTrailSpiralOrchestrator = require(
	Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TaggedTrailSpiralOrchestrator")
)

type Payload = {
	tagName: string?,
	sourcePath: string?,
	spawnCFrame: CFrame?,
	preferResolvedTarget: boolean?,
	playDelay: number?,
	includeTrail: boolean?,
	trailTagName: string?,
	trailSourcePath: string?,
	parentToSummonOrb: boolean?,
	resolvedSummonEntityId: string?,
	resolvedAllyUserId: number?,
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
		warn("[TaggedVfxOrchestrator] sourcePath not found in ReplicatedStorage:", payload.sourcePath)
		return {}
	end

	local tagName = if payload and payload.tagName and payload.tagName ~= "" then payload.tagName else DEFAULT_TAG_NAME
	return CollectionService:GetTagged(tagName)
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
	local function resolveSummonOrbParent(): BasePart?
		if not (payload and payload.parentToSummonOrb == true) then
			return nil
		end
		local folder = Workspace:FindFirstChild("SummonWorldVisuals")
		if not folder then
			return nil
		end
		local wantedEntityId = if payload and typeof(payload.resolvedSummonEntityId) == "string" and payload.resolvedSummonEntityId ~= ""
			then payload.resolvedSummonEntityId
			else nil
		local wantedOwner = if payload and typeof(payload.resolvedAllyUserId) == "number" then payload.resolvedAllyUserId else nil
		local ownerFallback: BasePart? = nil
		for _, ch in folder:GetChildren() do
			if not ch:IsA("BasePart") then
				continue
			end
			local part = ch :: BasePart
			local idAttr = part:GetAttribute("SummonEntityId")
			local idStr = if typeof(idAttr) == "string" then idAttr elseif typeof(idAttr) == "number" then tostring(idAttr) else nil
			if wantedEntityId and idStr == wantedEntityId then
				return part
			end
			if wantedOwner then
				local ownerAttr = part:GetAttribute("SummonOwnerUserId")
				if typeof(ownerAttr) == "number" and ownerAttr == wantedOwner and ownerFallback == nil then
					ownerFallback = part
				end
			end
		end
		return ownerFallback
	end
	local summonOrbParent = resolveSummonOrbParent()
	if summonOrbParent then
		clone.Parent = summonOrbParent
	elseif shouldFollow then
		clone.Parent = followRoot
	else
		clone.Parent = Workspace
	end
	local spawnCF = TargetResolver.resolveSpawnCFrame(
		source,
		payload and payload.spawnCFrame or nil,
		preferResolvedTarget
	)
	if spawnCF then
		if clone:IsA("Model") then
			clone:PivotTo(spawnCF)
		elseif clone:IsA("BasePart") then
			clone.CFrame = spawnCF
		end
	else
		if source:IsA("Model") and clone:IsA("Model") then
			clone:PivotTo(source:GetPivot())
		elseif source:IsA("BasePart") and clone:IsA("BasePart") then
			clone.CFrame = source.CFrame
		end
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
	if not (cloneRoot:IsA("Model") or cloneRoot:IsA("BasePart")) then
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
		local followCF = TargetResolver.resolveSpawnCFrame(source, nil, false)
		if not followCF then
			local followRoot = TargetResolver.resolveFollowRoot(source)
			if not followRoot then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				return
			end
			followCF = followRoot.CFrame
		end
		if cloneRoot:IsA("Model") then
			cloneRoot:PivotTo(followCF)
		else
			(cloneRoot :: BasePart).CFrame = followCF
		end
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
	debugLog("Play invoked:", "tag =", tagName, "source count =", #sourceRoots)

	for _, tagged in sourceRoots do
		-- EmitCount on tagged root means how many VFX system copies to spawn.
		local emitCount = math.max(1, math.floor(getNumericAttribute(tagged, EMIT_COUNT_ATTR) or DEFAULT_EMIT_COUNT))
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
		})
	end
end

return TaggedVfxOrchestrator
