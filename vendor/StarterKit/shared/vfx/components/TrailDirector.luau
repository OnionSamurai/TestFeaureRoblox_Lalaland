--!strict
-- TrailDirector separates trail object profile/emission from trail execution logic.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Components = Shared:WaitForChild("vfx"):WaitForChild("components")
local TrailSpiral = require(Components:WaitForChild("TrailSpiral"))
local TrailSpiralHeal = require(Components:WaitForChild("TrailSpiral_heal"))

export type Payload = {
	model: Model?,
	target: Instance?,
	spawnPosition: Vector3?,
	profileId: string?,
	profileTag: string?,
}

local SPAWN_OFFSET = Vector3.new(0, 0, 0)
local DEFAULT_PROFILE_TAG = "TrailSpiralProfile"
local TRAIL_BEHAVIOR_ATTR = "TrailBehavior"
local DEFAULT_TRAIL_BEHAVIOR = "Default"
local TRAIL_BEHAVIOR_DEFAULT = "Default"
local TRAIL_BEHAVIOR_HEAL = "Heal"
local DEBUG_BEHAVIOR_SWITCH = false

local TrailDirector = {}

local function debugBehavior(...)
	if not DEBUG_BEHAVIOR_SWITCH then
		return
	end
	print("[TrailDirector]", ...)
end

local function getBehaviorName(model: Model): string
	local value = model:GetAttribute(TRAIL_BEHAVIOR_ATTR)
	if typeof(value) ~= "string" or value == "" then
		return DEFAULT_TRAIL_BEHAVIOR
	end
	local lowered = string.lower(value)
	if lowered == string.lower(TRAIL_BEHAVIOR_HEAL) or lowered == "trailspiral_heal" then
		return TRAIL_BEHAVIOR_HEAL
	end
	return value
end

local function playBehaviorForModel(model: Model)
	local behavior = getBehaviorName(model)
	debugBehavior(
		"Behavior switch check:",
		"model =",
		model:GetFullName(),
		TRAIL_BEHAVIOR_ATTR .. "=",
		behavior
	)
	if behavior == TRAIL_BEHAVIOR_HEAL then
		debugBehavior("Routing to:", "TrailSpiral_heal")
		TrailSpiralHeal.playForModel(model)
		return
	end
	debugBehavior("Routing to:", "TrailSpiral (default)")
	TrailSpiral.playForModel(model)
end

local function getTargetCFrame(payload: Payload): CFrame
	if payload.spawnPosition then
		return CFrame.new(payload.spawnPosition + SPAWN_OFFSET)
	end

	local target = payload.target
	if not target then
		return CFrame.new(SPAWN_OFFSET)
	end

	if target:IsA("BasePart") then
		return CFrame.new(target.Position + SPAWN_OFFSET)
	elseif target:IsA("Model") then
		return target:GetPivot() + SPAWN_OFFSET
	end

	return CFrame.new(SPAWN_OFFSET)
end

local function getTaggedProfileModels(profileTag: string): { Model }
	local out = {}
	for _, tagged in CollectionService:GetTagged(profileTag) do
		if tagged:IsA("Model") and tagged:IsDescendantOf(Workspace) then
			table.insert(out, tagged)
		end
	end
	return out
end

local function getModelPosition(model: Model): Vector3
	return model:GetPivot().Position
end

local function resolveLiveProfileModel(payload: Payload?): Model?
	local profileTag = if payload and payload.profileTag and payload.profileTag ~= "" then payload.profileTag else DEFAULT_PROFILE_TAG
	local taggedProfiles = getTaggedProfileModels(profileTag)
	if #taggedProfiles == 0 then
		warn("[TrailDirector] No workspace profile model tagged with:", profileTag)
		return nil
	end

	if payload and payload.profileId then
		for _, model in taggedProfiles do
			local idAttr = model:GetAttribute("ProfileId")
			if typeof(idAttr) == "string" and idAttr == payload.profileId then
				return model
			end
		end
		warn("[TrailDirector] Tagged profile with ProfileId not found:", payload.profileId)
	end

	if payload and (payload.target or payload.spawnPosition) then
		local targetPos = getTargetCFrame(payload).Position
		local nearest = taggedProfiles[1]
		local nearestDist = (getModelPosition(nearest) - targetPos).Magnitude
		for i = 2, #taggedProfiles do
			local model = taggedProfiles[i]
			local dist = (getModelPosition(model) - targetPos).Magnitude
			if dist < nearestDist then
				nearest = model
				nearestDist = dist
			end
		end
		return nearest
	end

	return taggedProfiles[1]
end

local function emitTrailObject(payload: Payload?): (Model?, boolean)
	if payload and payload.model and payload.model:IsA("Model") then
		return payload.model, false
	end

	local template = resolveLiveProfileModel(payload)
	if not template then
		return nil, false
	end

	local clone = template:Clone()
	clone.Name = template.Name
	clone.Parent = workspace

	if payload and (payload.target or payload.spawnPosition) then
		clone:PivotTo(getTargetCFrame(payload))
	end

	return clone, true
end

function TrailDirector.play(payload: Payload?)
	local emittedModel, spawnedByDirector = emitTrailObject(payload)
	if emittedModel then
		playBehaviorForModel(emittedModel)
		if spawnedByDirector and emittedModel.Parent ~= nil then
			emittedModel:Destroy()
		end
		return
	end

	if payload and payload.target then
		-- Targeted play should not fall back to global scan.
		return
	end

	if TRAIL_BEHAVIOR_DEFAULT == TRAIL_BEHAVIOR_HEAL then
		TrailSpiralHeal.playAll()
		return
	end
	TrailSpiral.playAll()
end

return TrailDirector
