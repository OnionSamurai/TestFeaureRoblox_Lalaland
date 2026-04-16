--[[
	Ordered card instances, hand cap, replication seq.
]]

local Types = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Types"))

export type HandService = {
	cards: { Types.CardInstance },
	handMax: number,
}

local HandService = {}
HandService.__index = HandService

function HandService.new(handMax: number): HandService
	local self = setmetatable({
		cards = {},
		handMax = handMax,
	}, HandService)
	return self :: any
end

function HandService:emptySlots(): number
	return math.max(0, self.handMax - #self.cards)
end

function HandService:tryAddOne(card: Types.CardInstance): boolean
	if self:emptySlots() <= 0 then
		return false
	end
	table.insert(self.cards, card)
	return true
end

--- Returns number of cards actually added (min(N, S) clip).
function HandService:tryAddClipped(incoming: { Types.CardInstance }): number
	local added = 0
	for _, card in incoming do
		if self:emptySlots() <= 0 then
			break
		end
		table.insert(self.cards, card)
		added += 1
	end
	return added
end

function HandService:removeByInstanceId(instanceId: string): boolean
	for i, c in self.cards do
		if c.instanceId == instanceId then
			table.remove(self.cards, i)
			return true
		end
	end
	return false
end

function HandService:findByInstanceId(instanceId: string): Types.CardInstance?
	for _, c in self.cards do
		if c.instanceId == instanceId then
			return c
		end
	end
	return nil
end

return HandService

