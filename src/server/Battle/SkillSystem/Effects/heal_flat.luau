--!strict

local HealFlat = {}

function HealFlat.apply(effect: any, session: any, stateManager: any, ctx: any): { [string]: any }
	local amount = if type(effect.amount) == "number" then effect.amount else 0
	local applied = stateManager.applyHealToResolvedTarget(session, amount, if ctx then ctx.resolvedTarget else nil)
	if applied <= 0 then
		return {}
	end
	return {}
end

return HealFlat
