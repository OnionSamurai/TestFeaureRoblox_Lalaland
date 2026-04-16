--!strict
--[[
	Listens for BattlePlayVfx and forwards to shared VfxManager.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local vfxController = Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))
local TaggedVfxOrchestrator = require(vfxController:WaitForChild("TaggedVfxOrchestrator"))
local TaggedTrailSpiralOrchestrator = require(vfxController:WaitForChild("TaggedTrailSpiralOrchestrator"))

type SkillVfxPayload = {
	battleSessionId: string?,
	vfxSetId: string?,
	targetType: string?,
	sourcePath: string?,
	includeTrail: boolean?,
	trailSourcePath: string?,
	trailTagName: string?,
}

local janitor: any = nil
local registered = false

local function ensureVfxRegistrations()
	if registered then
		return
	end
	registered = true

	VfxManager.register("TaggedVfxOrchestrator", function(payload: any?)
		TaggedVfxOrchestrator.play(payload)
	end)

	VfxManager.register("TaggedTrailSpiralOrchestrator", function(payload: any?)
		TaggedTrailSpiralOrchestrator.play(payload)
	end)
end

local function buildVfxPayload(payload: SkillVfxPayload): { [string]: any }
	local targetType = if typeof(payload.targetType) == "string" and payload.targetType ~= "" then payload.targetType else "self"
	local sourcePath = if typeof(payload.sourcePath) == "string" and payload.sourcePath ~= ""
		then payload.sourcePath
		else "VFXasset/VFXset/Skills/Heal"

	return {
		sourcePath = sourcePath,
		tagName = "VFXset",
		targetType = targetType,
		includeTrail = payload.includeTrail == true,
		trailSourcePath = payload.trailSourcePath,
		trailTagName = payload.trailTagName,
	}
end

local function start()
	if janitor then
		return
	end

	janitor = Janitor.new()
	ensureVfxRegistrations()
	local remote = ReplicatedStorage:WaitForChild("BattlePlayVfx") :: RemoteEvent
	janitor:Add(remote.OnClientEvent:Connect(function(rawPayload: any)
		if typeof(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: SkillVfxPayload
		local vfxSetId = if typeof(payload.vfxSetId) == "string" and payload.vfxSetId ~= ""
			then payload.vfxSetId
			else "TaggedVfxOrchestrator"
		VfxManager.play(vfxSetId, buildVfxPayload(payload))
	end), "Disconnect")
end

local function stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return {
	start = start,
	stop = stop,
}
