--[[
	Deterministic front-centered arc slots around a character root (narrow cone, not a wide wrap).
	Used for pack spawn layout (totem-relative or `slotRoot` fan) and **one-shot engage layout**
	in `BattleNetwork` (ease hosts into fan before first snapshot) — not continuous follow.
]]

local MonsterSlotLayout = {}

--- Studs above the spawn anchor (character root or totem) for monster slot centers.
MonsterSlotLayout.SLOT_HEIGHT = 0

-- Narrow wedge in front of the character (was 150° — felt like surrounding the player).
local ARC_DEG = 58
-- Keep spacing in proportion to monster host size (~12×18×12 vs legacy ~4×6×4).
local BASE_RADIUS = 36
local MIN_SLOT_GAP = 18
-- Large monster hosts: keep slot-to-slot gap scaled up; min distance from player stays legacy ~20 studs.
local MIN_SLOT_DISTANCE_FROM_ROOT = 20
local MIN_FAN_CENTER_DISTANCE_FROM_ROOT = 20

local function resolveRadius(count: number): number
	if count <= 1 then
		return BASE_RADIUS
	end
	local arcRad = math.rad(ARC_DEG)
	local needed = (MIN_SLOT_GAP * (count - 1)) / arcRad
	return math.max(BASE_RADIUS, needed)
end

local function positionsInFan(center: Vector3, right: Vector3, forward: Vector3, count: number): { Vector3 }
	local out: { Vector3 } = table.create(count)
	if count <= 0 then
		return out
	end
	local radius = resolveRadius(count)
	if count == 1 then
		table.insert(out, center + forward * radius + Vector3.new(0, MonsterSlotLayout.SLOT_HEIGHT, 0))
		return out
	end
	local arcRad = math.rad(ARC_DEG)
	local start = -arcRad * 0.5
	local step = arcRad / (count - 1)
	local fanCenter = Vector3.zero
	for i = 1, count do
		local a = start + step * (i - 1)
		local x = math.sin(a) * radius
		local z = math.cos(a) * radius
		local pos = center + right * x + forward * z + Vector3.new(0, MonsterSlotLayout.SLOT_HEIGHT, 0)
		table.insert(out, pos)
		fanCenter += pos
	end

	fanCenter /= count
	local fanCenterDist = (Vector3.new(fanCenter.X, center.Y, fanCenter.Z) - center).Magnitude
	if fanCenterDist < MIN_FAN_CENTER_DISTANCE_FROM_ROOT then
		local push = MIN_FAN_CENTER_DISTANCE_FROM_ROOT - fanCenterDist
		for i, p in out do
			out[i] = p + forward * push
		end
	end

	for i, p in out do
		local horizontal = Vector3.new(p.X, center.Y, p.Z) - center
		local d = horizontal.Magnitude
		if d > 0 and d < MIN_SLOT_DISTANCE_FROM_ROOT then
			local corrected = center + horizontal.Unit * MIN_SLOT_DISTANCE_FROM_ROOT
			out[i] = Vector3.new(corrected.X, p.Y, corrected.Z)
		end
	end
	return out
end

--- Same arc as `positionsAroundRoot`, but fan opens along `forwardWorld` (XZ only) instead of HRP LookVector.
function MonsterSlotLayout.positionsAroundRootWithForward(root: BasePart, count: number, forwardWorld: Vector3): { Vector3 }
	local center = root.Position
	local f = Vector3.new(forwardWorld.X, 0, forwardWorld.Z)
	if f.Magnitude < 0.05 then
		return MonsterSlotLayout.positionsAroundRoot(root, count)
	end
	f = f.Unit
	local right = Vector3.new(-f.Z, 0, f.X)
	if right.Magnitude < 0.05 then
		return MonsterSlotLayout.positionsAroundRoot(root, count)
	end
	right = right.Unit
	return positionsInFan(center, right, f, count)
end

function MonsterSlotLayout.positionsAroundRoot(root: BasePart, count: number): { Vector3 }
	local center = root.Position
	return positionsInFan(center, root.CFrame.RightVector, root.CFrame.LookVector, count)
end

return MonsterSlotLayout
