--!strict
--[[
	Studio-only mocktest helper for VFXset preview and runtime-path checks.
	This module lives in `server_mocktest`, so it does not ship with production.project.json.

	Usage (Studio Command Bar):

		local Commands = require(game.ServerScriptService.Mocktest.vfx.VfxOrchestratorCommands)
		Commands.emitSelectedVfxSet() -- runtime orchestrator path (best in Play mode)
		Commands.previewSelectedVfxSetEditMode() -- direct preview (works in Edit mode)
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TaggedVfxOrchestrator = require(
	Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("TaggedVfxOrchestrator")
)

local VfxOrchestratorCommands = {}
local VFXSET_TAG = "VFXset"
local EMIT_COUNT_ATTR = "EmitCount"
local EMIT_DELAY_ATTR = "EmitDelay"
local EMIT_DURATION_ATTR = "EmitDuration"
local SOUND_DELAY_ATTR = "SoundDelay"
local SOUND_DURATION_ATTR = "SoundDuration"
local DEFAULT_SOUND_DURATION = 0.25
local PREVIEW_SOUND_CLEANUP_FALLBACK = 30
local DEBUG_PREFIX = "[VfxOrchestratorCommands]"

local function getSelectionService(): any?
	local ok, selectionOrErr = pcall(function()
		return game:GetService("Selection")
	end)
	if ok then
		return selectionOrErr
	end
	return nil
end

local function findTaggedAncestor(instance: Instance, tagName: string): Instance?
	local cur: Instance? = instance
	while cur do
		if CollectionService:HasTag(cur, tagName) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function getNumericAttribute(instance: Instance, attrName: string): number?
	local value = instance:GetAttribute(attrName)
	if typeof(value) == "number" then
		return value
	end
	return nil
end

local function getAccumulatedNumeric(instance: Instance, root: Instance, attrName: string): number
	local total = 0
	local current: Instance? = instance
	while current and current ~= root.Parent do
		local value = getNumericAttribute(current, attrName)
		if value and value > 0 then
			total += value
		end
		current = current.Parent
	end
	return total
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

local function getSelectedTaggedRoots(tagName: string): { Instance }
	local selectionService = getSelectionService()
	if not selectionService then
		warn("[VfxOrchestratorCommands] Selection service unavailable. Run from Studio Command Bar.")
		return {}
	end

	local selected = selectionService:Get()
	if #selected == 0 then
		warn("[VfxOrchestratorCommands] Nothing selected. Select a VFXset-tagged object first.")
		return {}
	end

	local roots: { Instance } = {}
	local seen: { [Instance]: boolean } = {}

	for _, item in selected do
		local root = findTaggedAncestor(item, tagName)
		if root then
			if not seen[root] then
				seen[root] = true
				table.insert(roots, root)
			end
		else
			warn("[VfxOrchestratorCommands] Skipped non-VFXset-tagged selection:", item:GetFullName())
		end
	end

	if #roots == 0 then
		warn("[VfxOrchestratorCommands] No valid VFXset-tagged selections found.")
	end

	return roots
end

function VfxOrchestratorCommands.emitSelectedVfxSet()
	local roots = getSelectedTaggedRoots(VFXSET_TAG)
	if #roots == 0 then
		return
	end
	local tempTag = "_TmpSelectedVfxSet_" .. HttpService:GenerateGUID(false)

	for _, root in roots do
		CollectionService:AddTag(root, tempTag)
	end

	TaggedVfxOrchestrator.play({
		tagName = tempTag,
	})

	for _, root in roots do
		if CollectionService:HasTag(root, tempTag) then
			CollectionService:RemoveTag(root, tempTag)
		end
	end
end

function VfxOrchestratorCommands.previewSelectedVfxSetEditMode(debugEnabled: boolean?)
	local roots = getSelectedTaggedRoots(VFXSET_TAG)
	if #roots == 0 then
		return
	end

	local emittedCount = 0
	local playedSoundCount = 0

	for _, root in roots do
		local all: { Instance } = { root }
		for _, descendant in root:GetDescendants() do
			table.insert(all, descendant)
		end

		for _, inst in all do
			if inst:IsA("ParticleEmitter") then
				local emitter = inst :: ParticleEmitter
				local emitCount = math.max(1, math.floor(getInheritedNumeric(emitter, root, EMIT_COUNT_ATTR) or 1))
				local emitDelay = math.max(0, getAccumulatedNumeric(emitter, root, EMIT_DELAY_ATTR))
				local lifetime = emitter.Lifetime
				local lifetimeTail = math.max(lifetime.Min, lifetime.Max)
				local emitDuration = math.max(0, getInheritedNumeric(emitter, root, EMIT_DURATION_ATTR) or lifetimeTail)
				task.delay(emitDelay, function()
					if emitter.Parent == nil then
						return
					end
					emitter.Enabled = true
					emitter:Emit(emitCount)
				end)
				task.delay(emitDelay + emitDuration, function()
					if emitter.Parent ~= nil then
						emitter.Enabled = false
					end
				end)
				emittedCount += 1
			elseif inst:IsA("Sound") then
				local sourceSound = inst :: Sound
				if sourceSound.SoundId == "" then
					warn(DEBUG_PREFIX, "Sound has empty SoundId:", sourceSound:GetFullName())
					continue
				end

				local emitStyleDelay = getAccumulatedNumeric(sourceSound, root, EMIT_DELAY_ATTR)
				local soundSpecificDelay = getAccumulatedNumeric(sourceSound, root, SOUND_DELAY_ATTR)
				local soundDelay = math.max(0, emitStyleDelay + soundSpecificDelay)
				local configuredDuration = getInheritedNumeric(sourceSound, root, SOUND_DURATION_ATTR)
				local soundDuration = math.max(
					0,
					configuredDuration
						or (if sourceSound.TimeLength > 0 then sourceSound.TimeLength else DEFAULT_SOUND_DURATION)
				)

				task.delay(soundDelay, function()
					if sourceSound.Parent == nil then
						return
					end
					-- Force audible preview without mutating source settings.
					local previewSound = sourceSound:Clone()
					previewSound.Name = sourceSound.Name .. "_EditPreview"
					previewSound.Parent = SoundService
					previewSound.Volume = math.max(previewSound.Volume, 1)
					previewSound.RollOffMaxDistance = math.max(previewSound.RollOffMaxDistance, 10000)
					previewSound.EmitterSize = math.max(previewSound.EmitterSize, 1000)
					previewSound.TimePosition = 0
					previewSound:Play()

					local cleanupDelay = if configuredDuration ~= nil
						then soundDuration
						else math.max(soundDuration, PREVIEW_SOUND_CLEANUP_FALLBACK)
					if debugEnabled == true then
						print(
							DEBUG_PREFIX,
							"Preview sound:",
							sourceSound:GetFullName(),
							"SoundId=",
							sourceSound.SoundId,
							"Delay=",
							soundDelay,
							"Duration=",
							soundDuration,
							"ConfiguredDuration=",
							configuredDuration,
							"CleanupDelay=",
							cleanupDelay
						)
					end

					task.delay(cleanupDelay, function()
						if previewSound.Parent ~= nil then
							if configuredDuration ~= nil then
								previewSound:Stop()
							end
							previewSound:Destroy()
						end
					end)
				end)
				playedSoundCount += 1
			end
		end
	end

	print(
		DEBUG_PREFIX,
		"Edit preview complete. Emitters:",
		emittedCount,
		"Sounds:",
		playedSoundCount
	)
end

function VfxOrchestratorCommands.preview()
	VfxOrchestratorCommands.previewSelectedVfxSetEditMode()
end

function VfxOrchestratorCommands.previewDebug()
	VfxOrchestratorCommands.previewSelectedVfxSetEditMode(true)
end

return VfxOrchestratorCommands
