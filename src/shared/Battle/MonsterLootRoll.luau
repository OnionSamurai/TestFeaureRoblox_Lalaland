--[[
	Weighted random loot picks (server or tests). No game services.
]]

export type LootEntry = {
	itemId: string,
	weight: number,
}

local MonsterLootRoll = {}

--- Picks `pickCount` independent weighted rolls. Skips empty itemId and the sentinel "none".
function MonsterLootRoll.rollItemIds(entries: { LootEntry }, pickCount: number, rng: Random?): { string }
	if #entries == 0 or pickCount <= 0 then
		return {}
	end
	local r = rng or Random.new()
	local totalWeight = 0
	for _, e in entries do
		local w = e.weight
		if type(w) == "number" and w > 0 then
			totalWeight += w
		end
	end
	if totalWeight <= 0 then
		return {}
	end

	local out: { string } = {}
	for _ = 1, pickCount do
		local roll = r:NextNumber(0, totalWeight)
		local acc = 0
		local picked: string? = nil
		for _, e in entries do
			local w = e.weight
			if type(w) == "number" and w > 0 then
				acc += w
				if roll <= acc then
					picked = e.itemId
					break
				end
			end
		end
		if picked and picked ~= "" and picked ~= "none" then
			table.insert(out, picked)
		end
	end
	return out
end

return MonsterLootRoll
