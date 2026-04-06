--[[
	Deterministic modifier evaluator.
	Order: add -> mul -> override -> clampMin -> clampMax
]]

local function applyValue(baseValue: number, entries: { { op: string, value: number } }): number
	local value = baseValue

	for _, e in entries do
		if e.op == "add" then
			value += e.value
		end
	end

	for _, e in entries do
		if e.op == "mul" then
			value *= e.value
		end
	end

	for _, e in entries do
		if e.op == "override" then
			value = e.value
		end
	end

	for _, e in entries do
		if e.op == "clampMin" then
			value = math.max(value, e.value)
		end
	end

	for _, e in entries do
		if e.op == "clampMax" then
			value = math.min(value, e.value)
		end
	end

	return value
end

local function evaluate(
	baseStats: { [string]: number },
	activeRows: { { stat: string, op: string, value: number } }
): { [string]: number }
	local grouped: { [string]: { { op: string, value: number } } } = {}
	for _, row in activeRows do
		grouped[row.stat] = grouped[row.stat] or {}
		table.insert(grouped[row.stat], { op = row.op, value = row.value })
	end

	local out: { [string]: number } = {}
	for stat, baseValue in pairs(baseStats) do
		local rows = grouped[stat]
		if rows then
			out[stat] = applyValue(baseValue, rows)
		else
			out[stat] = baseValue
		end
	end

	-- Allow modifiers to introduce a stat not present in baseStats.
	for stat, rows in pairs(grouped) do
		if out[stat] == nil then
			out[stat] = applyValue(0, rows)
		end
	end

	return out
end

return {
	evaluate = evaluate,
}
