--[[
	Runtime helpers for modifier instances (timed boosts, scope filtering).
]]

export type ModifierInstance = {
	instanceId: string,
	modifierId: string,
	appliedAtServerTime: number,
	durationSec: number,
	source: string?,
}

local function isExpired(instance: ModifierInstance, nowServerTime: number): boolean
	if instance.durationSec <= 0 then
		return false
	end
	return nowServerTime >= instance.appliedAtServerTime + instance.durationSec
end

local function activeRowsByScope(
	instances: { ModifierInstance },
	scope: string,
	nowServerTime: number,
	getDef: (string) -> { scope: string, stat: string, op: string, value: number }?
): { { stat: string, op: string, value: number } }
	local out: { { stat: string, op: string, value: number } } = {}
	for _, instance in instances do
		if not isExpired(instance, nowServerTime) then
			local def = getDef(instance.modifierId)
			if def and def.scope == scope then
				table.insert(out, {
					stat = def.stat,
					op = def.op,
					value = def.value,
				})
			end
		end
	end
	return out
end

return {
	isExpired = isExpired,
	activeRowsByScope = activeRowsByScope,
}
