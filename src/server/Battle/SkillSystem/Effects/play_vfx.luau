--!strict

local DEFAULT_TARGET_TYPE = "self"
local DEFAULT_VFX_SET_ID = "TaggedVfxOrchestrator"
local DEFAULT_SOURCE_PATH = "Assets/VFXs/VFXset/Skills/Heal"

local PlayVfx = {}

function PlayVfx.apply(effect: any, _session: any, _stateManager: any, ctx: any): { [string]: any }
	local targetType = if type(effect.targetType) == "string" and effect.targetType ~= ""
		then effect.targetType
		else DEFAULT_TARGET_TYPE
	local vfxSetId = if type(effect.vfxSetId) == "string" and effect.vfxSetId ~= ""
		then effect.vfxSetId
		else DEFAULT_VFX_SET_ID
	local sourcePath = if type(effect.sourcePath) == "string" and effect.sourcePath ~= ""
		then effect.sourcePath
		else DEFAULT_SOURCE_PATH

	local resolvedSummonEntityId: string? = nil
	if ctx.resolvedTarget and typeof((ctx.resolvedTarget :: any).summonEntityId) == "string" then
		local s = (ctx.resolvedTarget :: any).summonEntityId
		if s ~= "" then
			resolvedSummonEntityId = s
		end
	end

	return {
		vfx = {
			cardDefId = ctx.cardDefId,
			battleSessionId = ctx.battleSessionId,
			targetType = targetType,
			requestedTargetId = ctx.requestedTargetId,
			resolvedTargetKind = if ctx.resolvedTarget then ctx.resolvedTarget.kind else nil,
			resolvedAllyUserId = if ctx.resolvedTarget then ctx.resolvedTarget.allyUserId else nil,
			resolvedAllyWorldCenter = if ctx.resolvedTarget then ctx.resolvedTarget.allyWorldCenter else nil,
			resolvedAllyIsHumanoid = if ctx.resolvedTarget then ctx.resolvedTarget.allyIsHumanoid else nil,
			resolvedSummonEntityId = resolvedSummonEntityId,
			resolvedEnemyTargetId = if ctx.resolvedTarget then ctx.resolvedTarget.enemyTargetId else nil,
			resolvedFreeOrigin = if ctx.resolvedTarget then ctx.resolvedTarget.freeOrigin else nil,
			resolvedFreeDirection = if ctx.resolvedTarget then ctx.resolvedTarget.freeDirection else nil,
			resolvedFreeRange = if ctx.resolvedTarget then ctx.resolvedTarget.freeRange else nil,
			vfxSetId = vfxSetId,
			sourcePath = sourcePath,
			includeTrail = effect.includeTrail == true,
			trailSourcePath = if type(effect.trailSourcePath) == "string" then effect.trailSourcePath else sourcePath,
			trailTagName = if type(effect.trailTagName) == "string" then effect.trailTagName else nil,
		},
	}
end

return PlayVfx
