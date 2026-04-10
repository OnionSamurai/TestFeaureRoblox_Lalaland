local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local MonsterRuntime = require(script.Parent:WaitForChild("MonsterRuntime"))
local PatrolRandom = require(script.Parent:WaitForChild("Behaviors"):WaitForChild("PatrolRandom"))

export type PackRuntime = {
	packId: string,
	zoneId: string,
	monsterRuntimes: { any },
	destroy: (self: PackRuntime) -> (),
}

local PackRuntime = {}
PackRuntime.__index = PackRuntime

local MONSTER_HALF_HEIGHT = 3 --- Part height 6; keep feet near totem vertical anchor.

local function spawnPart(pos: Vector3, name: string): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(4, 6, 4)
	p.Anchored = true
	p.CanCollide = true
	p.Material = Enum.Material.Slate
	p.Color = Color3.fromRGB(140, 88, 88)
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	return p
end

--- Horizontal clearance so the monster cube does not spawn centered inside a large totem part.
local function minHorizontalSpawnRadiusFromTotem(totem: BasePart): number
	local halfX = totem.Size.X * 0.5
	local halfZ = totem.Size.Z * 0.5
	local corner = math.sqrt(halfX * halfX + halfZ * halfZ)
	local monsterHalf = 2 --- Part size 4 on XZ
	return corner + monsterHalf + 2
end

function PackRuntime.spawn(zoneDef: any, totem: BasePart, count: number, totemSpawnId: string?): PackRuntime
	local packId = ("pack_%s"):format(HttpService:GenerateGUID(false))
	local runtimes: { any } = {}
	local primaryMonsterId = zoneDef.allowedMonsterIds[math.random(1, #zoneDef.allowedMonsterIds)]
	local minRing = math.max(zoneDef.patrolRadius * 0.35, minHorizontalSpawnRadiusFromTotem(totem))
	local maxRing = math.max(minRing + 1, zoneDef.patrolRadius)
	for i = 1, count do
		local theta = math.random() * math.pi * 2
		local dist = minRing + math.random() * (maxRing - minRing)
		local offset = Vector3.new(math.cos(theta) * dist, 0, math.sin(theta) * dist)
		local pos = totem.Position + offset + Vector3.new(0, MONSTER_HALF_HEIGHT, 0)
		local part = spawnPart(pos, ("ZoneMonster_%d"):format(i))
		local monsterId = primaryMonsterId
		local targetId = ("bt_%s"):format(HttpService:GenerateGUID(false))
		part:SetAttribute("MonsterId", monsterId)
		part:SetAttribute("BattleTargetId", targetId)
		part:SetAttribute("ZoneId", zoneDef.zoneId)
		part:SetAttribute("PackId", packId)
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
			baseColor = part.Color,
		})
		PatrolRandom.start(rt)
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
