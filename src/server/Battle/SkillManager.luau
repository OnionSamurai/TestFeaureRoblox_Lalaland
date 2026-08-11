--!strict
--[[
	SkillManager (A-version): card-triggered skill effects and VFX dispatch.
	Designed as a small seam so it can evolve into staged SkillManager flow later.
]]

local StateManager = require(script.Parent:WaitForChild("StateManager"):WaitForChild("StateManager"))
local SkillExecutor = require(script.Parent:WaitForChild("SkillSystem"):WaitForChild("SkillExecutor"))
local BattleVfxNetwork = require(script.Parent:WaitForChild("BattleVfxNetwork"))

type CardSkillDef = {
	id: string,
	effects: { any }?,
	targetType: string?,
	healAmount: number?,
	vfxSetId: string?,
	vfxSourcePath: string?,
}

type SkillContext = {
	player: Player,
	battleSessionId: string,
	requestedTargetId: string?,
	resolvedTarget: any?,
}

type SkillSession = {
	playerHpCurrent: number,
	playerHpMax: number,
}

local DEFAULT_HEAL_TARGET_TYPE = "self"
local DEFAULT_HEAL_VFX_SET_ID = "TaggedVfxOrchestrator"
local DEFAULT_HEAL_SOURCE_PATH = "Assets/VFXs/VFXset/Skills/Heal"
--- World heal / skill FX: witnesses must see it (vendor VfxNetwork.fireToAll pattern).
local DEFAULT_SKILL_VFX_GATEWAY: BattleVfxNetwork.VfxGateway = "broadcast"

local SkillManager = {}

local function resolveVfxGateway(payload: { [string]: any }): BattleVfxNetwork.VfxGateway
	local raw = payload.vfxGateway
	if raw == "client" then
		return "client"
	end
	if raw == "broadcast" then
		return "broadcast"
	end
	return DEFAULT_SKILL_VFX_GATEWAY
end

local function normalizeEffects(cardDef: CardSkillDef): { any }
	if type(cardDef.effects) == "table" and #cardDef.effects > 0 then
		return cardDef.effects
	end
	local out: { any } = {}
	local healAmount = if type(cardDef.healAmount) == "number" then math.max(0, math.floor(cardDef.healAmount)) else 0
	if healAmount > 0 then
		table.insert(out, {
			type = "heal_flat",
			amount = healAmount,
		})
	end
	local targetType = if type(cardDef.targetType) == "string" and #cardDef.targetType > 0
		then cardDef.targetType
		else DEFAULT_HEAL_TARGET_TYPE
	local vfxSetId = if type(cardDef.vfxSetId) == "string" and #cardDef.vfxSetId > 0
		then cardDef.vfxSetId
		else DEFAULT_HEAL_VFX_SET_ID
	local vfxSourcePath = if type(cardDef.vfxSourcePath) == "string" and #cardDef.vfxSourcePath > 0
		then cardDef.vfxSourcePath
		else DEFAULT_HEAL_SOURCE_PATH
	table.insert(out, {
		type = "play_vfx",
		targetType = targetType,
		vfxSetId = vfxSetId,
		sourcePath = vfxSourcePath,
		includeTrail = true,
		trailSourcePath = vfxSourcePath,
		vfxGateway = DEFAULT_SKILL_VFX_GATEWAY,
	})
	return out
end

function SkillManager.canHandleCard(cardDef: CardSkillDef?): boolean
	if not cardDef then
		return false
	end
	if type(cardDef.effects) == "table" and #cardDef.effects > 0 then
		return true
	end
	return type(cardDef.healAmount) == "number" and cardDef.healAmount > 0
end

function SkillManager.playCardSkill(session: SkillSession, cardDef: CardSkillDef, ctx: SkillContext): boolean
	local effects = normalizeEffects(cardDef)
	if #effects == 0 then
		return false
	end

	local result = SkillExecutor.execute(effects, session, StateManager, {
		player = ctx.player,
		battleSessionId = ctx.battleSessionId,
		requestedTargetId = ctx.requestedTargetId,
		resolvedTarget = ctx.resolvedTarget,
		cardDefId = cardDef.id,
	})
	for _, vfxPayload in result.vfxEvents do
		BattleVfxNetwork.fire(resolveVfxGateway(vfxPayload), ctx.player, vfxPayload)
	end
	return result.handled
end

return SkillManager
