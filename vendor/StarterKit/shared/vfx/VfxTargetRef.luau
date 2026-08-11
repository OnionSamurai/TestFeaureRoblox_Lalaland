--!strict
--[[
	Presentation target contract for VFX dispatch.

	- **affiliation** — relationship for this VFX event (self / ally / enemy / world).
	- **anchorKind + anchorId** — lookup key for where to spawn (not the caster unless self-cast).
]]

export type Affiliation = "self" | "ally" | "enemy" | "world"

export type AnchorKind = "localPlayer" | "player" | "companion" | "entity" | "worldPoint" | "freeRay"

export type VfxTargetRef = {
	affiliation: Affiliation,
	anchorKind: AnchorKind,
	anchorId: string?,
	worldCenter: Vector3?,
	spawnCFrame: CFrame?,
	follow: boolean?,
	scopeId: string?,
	freeOrigin: Vector3?,
	freeDirection: Vector3?,
	freeRange: number?,
}

--- Wire shape for **`PlayVfx`** remote (server → client).
export type PlayVfxPayload = {
	scopeId: string?,
	vfxSetId: string?,
	targetType: string?,
	sourcePath: string?,
	includeTrail: boolean?,
	trailSourcePath: string?,
	trailTagName: string?,
	resolvedTargetKind: string?,
	resolvedAllyUserId: number?,
	resolvedAllyWorldCenter: Vector3?,
	resolvedEntityId: string?,
	resolvedCompanionId: string?,
	resolvedFreeOrigin: Vector3?,
	resolvedFreeDirection: Vector3?,
	resolvedFreeRange: number?,
	--- Family-aware style (colorProfileId?, tiltOverlayProfileId?, radius, speed, count).
	vfxStyle: { [string]: any }?,
}

local function normalizeAffiliation(kind: string?): Affiliation
	if kind == "self" then
		return "self"
	end
	if kind == "ally" then
		return "ally"
	end
	if kind == "enemy" then
		return "enemy"
	end
	return "world"
end

local VfxTargetRefModule = {}

function VfxTargetRefModule.fromPlayVfxPayload(payload: PlayVfxPayload): VfxTargetRef?
	local kind = payload.resolvedTargetKind
	if typeof(kind) ~= "string" or kind == "" then
		return nil
	end

	local affiliation = normalizeAffiliation(kind)

	if kind == "free" then
		return {
			affiliation = "world",
			anchorKind = "freeRay",
			anchorId = nil,
			freeOrigin = payload.resolvedFreeOrigin,
			freeDirection = payload.resolvedFreeDirection,
			freeRange = payload.resolvedFreeRange,
			scopeId = payload.scopeId,
		}
	end

	if kind == "enemy" then
		local entityId = payload.resolvedEntityId
		if typeof(entityId) ~= "string" or entityId == "" then
			return nil
		end
		return {
			affiliation = "enemy",
			anchorKind = "entity",
			anchorId = entityId,
			scopeId = payload.scopeId,
		}
	end

	if kind == "self" or kind == "ally" then
		local companionId = payload.resolvedCompanionId
		if typeof(companionId) == "string" and companionId ~= "" then
			return {
				affiliation = affiliation,
				anchorKind = "companion",
				anchorId = companionId,
				worldCenter = payload.resolvedAllyWorldCenter,
				scopeId = payload.scopeId,
			}
		end
		if typeof(payload.resolvedAllyWorldCenter) == "Vector3" then
			return {
				affiliation = affiliation,
				anchorKind = "worldPoint",
				anchorId = nil,
				worldCenter = payload.resolvedAllyWorldCenter,
				scopeId = payload.scopeId,
			}
		end
		local uid = payload.resolvedAllyUserId
		if typeof(uid) == "number" then
			-- Always resolve by userId so **broadcast** witnesses spawn on the same body
			-- (not each client's LocalPlayer). Affiliation stays self/ally from kind.
			return {
				affiliation = affiliation,
				anchorKind = "player",
				anchorId = tostring(math.floor(uid)),
				scopeId = payload.scopeId,
			}
		end
		-- Self with no userId: fall back to receiving client's LocalPlayer (local-only demos).
		if kind == "self" then
			return {
				affiliation = "self",
				anchorKind = "localPlayer",
				anchorId = nil,
				scopeId = payload.scopeId,
			}
		end
	end

	return nil
end

return VfxTargetRefModule
