--[[
	Create card instances from defs; catalog is source of truth for cost.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Types"))

local function createInstanceFromDef(
	catalog: { get: (string) -> { id: string, cost: number, label: string }? },
	defId: string,
	meta: { sourceGeneratorId: string?, summonOwnerEntityId: string? }?
): Types.CardInstance?
	local def = catalog.get(defId)
	if not def then
		return nil
	end
	return {
		instanceId = HttpService:GenerateGUID(false),
		defId = def.id,
		label = def.label,
		cost = def.cost,
		sourceGeneratorId = if meta then meta.sourceGeneratorId else nil,
		summonOwnerEntityId = if meta then meta.summonOwnerEntityId else nil,
	}
end

local function pickRandomDefId(pool: { string }): string?
	if #pool == 0 then
		return nil
	end
	return pool[math.random(1, #pool)]
end

return {
	createInstanceFromDef = createInstanceFromDef,
	pickRandomDefId = pickRandomDefId,
}

