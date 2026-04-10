--[[
	Aggregates modifier modules: Reward, Enemy, Buff, Debuff.
]]

export type ModifierScope = "player" | "enemyMonster" | "reward"
export type ModifierOp = "add" | "mul" | "override" | "clampMin" | "clampMax"

export type ModifierDef = {
	id: string,
	scope: ModifierScope,
	stat: string,
	op: ModifierOp,
	value: number,
	--- When "shield", value is starting shield HP on the encounter; absorbs damage before HP.
	kind: string?,
}

local parent = script.Parent

local Reward = require(parent:WaitForChild("Reward"):WaitForChild("Registry"))
local Enemy = require(parent:WaitForChild("Enemy"):WaitForChild("Registry"))
local Buff = require(parent:WaitForChild("Buff"):WaitForChild("Registry"))
local Debuff = require(parent:WaitForChild("Debuff"):WaitForChild("Registry"))

local defs: { ModifierDef } = {}
local byId: { [string]: ModifierDef } = {}

local function append(chunk: { ModifierDef })
	for _, def in chunk do
		if byId[def.id] ~= nil then
			error(('[Modifier/Registry] duplicate modifier id "%s"'):format(def.id), 0)
		end
		byId[def.id] = def
		table.insert(defs, def)
	end
end

append(Reward.DEFS :: { ModifierDef })
append(Enemy.DEFS :: { ModifierDef })
append(Buff.DEFS :: { ModifierDef })
append(Debuff.DEFS :: { ModifierDef })

local function get(modifierId: string): ModifierDef?
	return byId[modifierId]
end

return {
	DEFS = defs,
	get = get,
}
