local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local MonsterRuntime = require(script.Parent:WaitForChild("Monsters"):WaitForChild("MonsterRuntime"))
local MonsterSpawnVisual = require(script.Parent:WaitForChild("Monsters"):WaitForChild("MonsterSpawnVisual"))
local pre_spawn_monster = require(script.Parent:WaitForChild("Behaviors"):WaitForChild("pre_spawn_monster"))
local FanPortalWander = require(script.Parent:WaitForChild("Behaviors"):WaitForChild("FanPortalWander"))
local MonsterSlotLayout = require(script.Parent:WaitForChild("Monsters"):WaitForChild("MonsterSlotLayout"))

export type PackRuntime = {
	packId: string,
	zoneId: string,
	monsterRuntimes: { any },
	destroy: (self: PackRuntime) -> (),
}

local PackRuntime = {}
PackRuntime.__index = PackRuntime

local PRE_SPAWN_STAGGER_SEC = 0.25 --- When count > 1, delay each next monster’s rise this much.

--- Horizontal clearance so the monster cube does not spawn centered inside a large totem part.
local function minHorizontalSpawnRadiusFromTotem(totem: BasePart): number
	local halfX = totem.Size.X * 0.5
	local halfZ = totem.Size.Z * 0.5
	local corner = math.sqrt(halfX * halfX + halfZ * halfZ)
	local monsterHalf = 2 --- Part size 4 on XZ
	return corner + monsterHalf + 2
end

function PackRuntime.spawn(zoneDef: any, totem: BasePart, count: number, totemSpawnId: string?, slotRoot: BasePart?): PackRuntime
	local packId = ("pack_%s"):format(HttpService:GenerateGUID(false))
	local runtimes: { any } = {}
	local primaryMonsterId = zoneDef.allowedMonsterIds[math.random(1, #zoneDef.allowedMonsterIds)]
	local slotPositions = if slotRoot then MonsterSlotLayout.positionsAroundRoot(slotRoot, count) else nil
	local minRing = math.max(zoneDef.patrolRadius * 0.35, minHorizontalSpawnRadiusFromTotem(totem))
	local maxRing = math.max(minRing + 1, zoneDef.patrolRadius)
	for i = 1, count do
		local pos = nil :: Vector3?
		if slotPositions and slotPositions[i] then
			pos = slotPositions[i]
		else
			local theta = math.random() * math.pi * 2
			local dist = minRing + math.random() * (maxRing - minRing)
			local offset = Vector3.new(math.cos(theta) * dist, 0, math.sin(theta) * dist)
			pos = totem.Position + offset + Vector3.new(0, MonsterSlotLayout.SLOT_HEIGHT, 0)
		end
		local monsterId = primaryMonsterId
		local part = select(1, MonsterSpawnVisual.createHost(pos, ("ZoneMonster_%d"):format(i), monsterId))
		local targetId = ("bt_%s"):format(HttpService:GenerateGUID(false))
		part:SetAttribute("MonsterId", monsterId)
		part:SetAttribute("BattleTargetId", targetId)
		part:SetAttribute("ZoneId", zoneDef.zoneId)
		part:SetAttribute("PackId", packId)
		--- Replicated target slot (world). Client engage camera uses this so fan center is correct while pre-spawn is staggered.
		part:SetAttribute("MonsterSlotFinalPos", pos)
		if totemSpawnId and totemSpawnId ~= "" then
			part:SetAttribute("TotemSpawnId", totemSpawnId)
		end
		CollectionService:AddTag(part, "monster")
		local rt = MonsterRuntime.new(part, {
			monsterId = monsterId,
			battleTargetId = targetId,
			zoneId = zoneDef.zoneId,
			packId = packId,
			engageDistance = zoneDef.engageDistance,
			patrolRadius = zoneDef.patrolRadius,
			slotAnchorWorld = pos,
			baseColor = part.Color,
			preSpawnComplete = false,
		})
		local stagger = if count > 1 then (i - 1) * PRE_SPAWN_STAGGER_SEC else 0
		pre_spawn_monster.start(rt, pos, stagger)
		FanPortalWander.start(rt)
		rt:syncWorldAppearance()
		table.insert(runtimes, rt)
	end
	return setmetatable({
		packId = packId,
		zoneId = zoneDef.zoneId,
		monsterRuntimes = runtimes,
	}, PackRuntime)
end

function PackRuntime:destroy()
	for _, rt in self.monsterRuntimes do
		rt:destroy()
		if rt.host and rt.host.Parent then
			rt.host:Destroy()
		end
	end
	self.monsterRuntimes = {}
end

return PackRuntime
