--!strict

local HealFlat = {}

function HealFlat.apply(effect: any, session: any, stateManager: any, _ctx: any): { [string]: any }
	local amount = if type(effect.amount) == "number" then effect.amount else 0
	local applied = stateManager.applyHealToPlayer(session, amount)
	if applied <= 0 then
		return {}
	end
	return {}
end

return HealFlat
