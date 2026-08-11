--!strict
--[[
	Builds **`VfxManager` / TaggedVfxOrchestrator** payloads from **`PlayVfx`** wire tables.
]]

local VfxTargetRefModule = require(script.Parent:WaitForChild("VfxTargetRef"))
local VfxTargetResolver = require(script.Parent:WaitForChild("VfxTargetResolver"))
local VfxStyle = require(script.Parent:WaitForChild("VfxStyle"))

export type PlayVfxPayload = VfxTargetRefModule.PlayVfxPayload

local VfxOrchestratorPayload = {}

function VfxOrchestratorPayload.resolveSpawnCFrame(payload: PlayVfxPayload): CFrame?
	return VfxTargetResolver.resolveFromPayload(payload)
end

function VfxOrchestratorPayload.buildOrchestratorPayload(payload: PlayVfxPayload): { [string]: any }
	local targetType = if typeof(payload.targetType) == "string" and payload.targetType ~= "" then payload.targetType else "self"
	local sourcePath = if typeof(payload.sourcePath) == "string" and payload.sourcePath ~= ""
		then payload.sourcePath
		else "Assets/VFXs/VFXset/Skills/Heal"

	-- Prefer payload spawn over asset Target=self/hrp (LocalPlayer) so broadcast
	-- witnesses attach to the resolved player / entity, not themselves.
	local hasResolvedAnchor = payload.resolvedEntityId ~= nil
		or payload.resolvedCompanionId ~= nil
		or typeof(payload.resolvedAllyUserId) == "number"
		or typeof(payload.resolvedAllyWorldCenter) == "Vector3"
	return {
		sourcePath = sourcePath,
		tagName = "VFXset",
		targetType = targetType,
		spawnCFrame = VfxOrchestratorPayload.resolveSpawnCFrame(payload),
		preferResolvedTarget = hasResolvedAnchor,
		resolvedEntityId = payload.resolvedEntityId,
		resolvedCompanionId = payload.resolvedCompanionId,
		resolvedAllyUserId = payload.resolvedAllyUserId,
		includeTrail = payload.includeTrail == true,
		trailSourcePath = payload.trailSourcePath,
		trailTagName = payload.trailTagName,
		vfxStyle = VfxStyle.normalize(payload.vfxStyle),
	}
end

return VfxOrchestratorPayload
