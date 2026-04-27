--!strict

local HealMissingPct = {}

function HealMissingPct.apply(effect: any, session: any, stateManager: any, ctx: any): { [string]: any }
	local pct = if type(effect.pct) == "number" then effect.pct else 0
	if pct <= 0 then
		return {}
	end
	local missing = stateManager.getMissingPlayerHp(session)
	if missing <= 0 then
		return {}
	end
	local amount = math.max(0, missing * pct)
	stateManager.applyHealToResolvedTarget(session, amount, if ctx then ctx.resolvedTarget else nil)
	return {}
end

return HealMissingPct
