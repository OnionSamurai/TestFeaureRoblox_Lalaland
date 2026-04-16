--[[
	Deterministic fan/wrap slots around a character root.
	Used for spawn placement and in-session repositioning.
]]

local MonsterSlotLayout = {}

--- Studs above the spawn anchor (character root or totem) for monster slot centers.
MonsterSlotLayout.SLOT_HEIGHT = 0

local ARC_DEG = 150
local BASE_RADIUS = 12
local MIN_SLOT_GAP = 6

local function resolveRadius(count: number): number
	if count <= 1 then
		return BASE_RADIUS
	end
	local arcRad = math.rad(ARC_DEG)
	local needed = (MIN_SLOT_GAP * (count - 1)) / arcRad
	return math.max(BASE_RADIUS, needed)
end

function MonsterSlotLayout.positionsAroundRoot(root: BasePart, count: number): { Vector3 }
	local out: { Vector3 } = table.create(count)
	if count <= 0 then
		return out
	end
	local center = root.Position
	local right = root.CFrame.RightVector
	local forward = root.CFrame.LookVector
	local radius = resolveRadius(count)
	if count == 1 then
		table.insert(out, center + forward * radius + Vector3.new(0, MonsterSlotLayout.SLOT_HEIGHT, 0))
		return out
	end
	local arcRad = math.rad(ARC_DEG)
	local start = -arcRad * 0.5
	local step = arcRad / (count - 1)
	for i = 1, count do
		local a = start + step * (i - 1)
		local x = math.sin(a) * radius
		local z = math.cos(a) * radius
		local pos = center + right * x + forward * z + Vector3.new(0, MonsterSlotLayout.SLOT_HEIGHT, 0)
		table.insert(out, pos)
	end
	return out
end

return MonsterSlotLayout

