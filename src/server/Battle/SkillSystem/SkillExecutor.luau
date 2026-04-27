--!strict

local EffectRegistry = require(script.Parent:WaitForChild("EffectRegistry"))

export type SkillContext = {
	player: Player,
	battleSessionId: string,
	requestedTargetId: string?,
	resolvedTarget: any?,
	cardDefId: string?,
}

export type ExecuteResult = {
	handled: boolean,
	vfxEvents: { [number]: { [string]: any } },
}

local SkillExecutor = {}

function SkillExecutor.execute(effects: { any }, session: any, stateManager: any, ctx: SkillContext): ExecuteResult
	local handled = false
	local vfxEvents: { [number]: { [string]: any } } = {}

	for _, effect in effects do
		if type(effect) ~= "table" then
			continue
		end
		local effectType = effect.type
		if type(effectType) ~= "string" or effectType == "" then
			continue
		end
		local handler = EffectRegistry[effectType]
		if type(handler) ~= "table" or type(handler.apply) ~= "function" then
			warn(("[SkillExecutor] Unknown effect type '%s'"):format(effectType))
			continue
		end
		handled = true
		local output = handler.apply(effect, session, stateManager, ctx)
		if type(output) == "table" and type(output.vfx) == "table" then
			table.insert(vfxEvents, output.vfx)
		end
	end

	return {
		handled = handled,
		vfxEvents = vfxEvents,
	}
end

return SkillExecutor
