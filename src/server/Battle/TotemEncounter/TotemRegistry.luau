--[[
	Tagged **battleradius** or legacy **battle** instances → one record each (spawn id, packs, anchor).

	Design: **Zone** data (via instance `ZoneId`) owns the monster set and pack rules.
	World anchors here are only spawn execution: resolve `zoneDef`, anchor geometry, registry.
]]

local HttpService = game:GetService("HttpService")

local CatalogIndex = require(script.Parent.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))

local function readZoneDefFromTagged(inst: Instance): any?
	local zoneId = inst:GetAttribute("ZoneId")
	if typeof(zoneId) == "string" and zoneId ~= "" then
		local byZoneId = CatalogIndex.ZoneDefs.getByZoneId(zoneId)
		if byZoneId then
			return byZoneId
		end
		local byId = CatalogIndex.ZoneDefs.get(zoneId)
		if byId then
			return byId
		end
	end
	return CatalogIndex.ZoneDefs.DEFS[1]
end

local function resolveTotemPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart
		end
		return inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function countAliveRuntimes(rec: any): number
	local n = 0
	for _, pack in rec.packs do
		for _, rt in pack.monsterRuntimes do
			if rt.host and rt.host:IsDescendantOf(workspace) then
				n += 1
			end
		end
	end
	return n
end

export type TotemRecord = {
	spawnId: string,
	taggedRoot: Instance?,
	totemPart: BasePart?,
	anchorWorldPosition: Vector3?,
	zoneDef: any,
	packs: { any },
}

local totemsBySpawnId: { [string]: TotemRecord } = {}
local spawnIdByTagged: { [Instance]: string } = {}

local TotemRegistry = {}

function TotemRegistry.register(taggedRoot: Instance): string?
	local existing = spawnIdByTagged[taggedRoot]
	if existing and totemsBySpawnId[existing] then
		return existing
	end
	local zoneDef = readZoneDefFromTagged(taggedRoot)
	if not zoneDef then
		return nil
	end
	local totemPart = resolveTotemPart(taggedRoot)
	if not totemPart then
		return nil
	end
	local spawnId = taggedRoot:GetAttribute("TotemSpawnId")
	if typeof(spawnId) ~= "string" or spawnId == "" then
		spawnId = HttpService:GenerateGUID(false)
		taggedRoot:SetAttribute("TotemSpawnId", spawnId)
	end
	local rec: TotemRecord = {
		spawnId = spawnId,
		taggedRoot = taggedRoot,
		totemPart = totemPart,
		anchorWorldPosition = nil,
		zoneDef = zoneDef,
		packs = {},
	}
	totemsBySpawnId[spawnId] = rec
	spawnIdByTagged[taggedRoot] = spawnId
	return spawnId
end

function TotemRegistry.detachTotemVisual(rec: TotemRecord)
	local root = rec.taggedRoot
	if root then
		spawnIdByTagged[root] = nil
	end
	local anchor = Vector3.zero
	if rec.totemPart and rec.totemPart.Parent then
		anchor = rec.totemPart.Position
	elseif root and root.Parent then
		anchor = if root:IsA("Model") then root:GetPivot().Position else (root :: BasePart).Position
	end
	rec.anchorWorldPosition = anchor
	rec.taggedRoot = nil
	rec.totemPart = nil
end

function TotemRegistry.unregisterByTaggedRoot(taggedRoot: Instance)
	local sid = spawnIdByTagged[taggedRoot]
	if not sid then
		return
	end
	local rec = totemsBySpawnId[sid]
	spawnIdByTagged[taggedRoot] = nil
	if not rec then
		return
	end
	if countAliveRuntimes(rec) > 0 then
		TotemRegistry.detachTotemVisual(rec)
		return
	end
	totemsBySpawnId[sid] = nil
end

function TotemRegistry.get(spawnId: string): TotemRecord?
	return totemsBySpawnId[spawnId]
end

function TotemRegistry.remove(spawnId: string)
	local rec = totemsBySpawnId[spawnId]
	if not rec then
		return
	end
	local root = rec.taggedRoot
	if root then
		spawnIdByTagged[root] = nil
	end
	totemsBySpawnId[spawnId] = nil
end

function TotemRegistry.getAllRecords(): { TotemRecord }
	local out: { TotemRecord } = {}
	for _, r in totemsBySpawnId do
		table.insert(out, r)
	end
	return out
end

return TotemRegistry
