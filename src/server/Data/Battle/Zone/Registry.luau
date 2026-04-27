--[[
	Zone catalog: each entry defines the **monster set and encounter rules** for that zone.
	Encounter anchors (CollectionService tag `battleradius`) reference a zone by `ZoneId`; they do not duplicate pool/pack config per pillar.
]]

export type ZoneDef = {
	id: string,
	label: string,
	zoneId: string,
	allowedMonsterIds: { string },
	packSizeMin: number,
	packSizeMax: number,
	activationDistance: number,
	engageDistance: number,
	breakDistance: number,
	patrolRadius: number,
	respawnCooldownSec: number,
	maxAlive: number,
	maxReinforcementSlots: number,
	--- If false, only manual/engage fallback spawns apply (no heartbeat top-up).
	passiveSpawnEnabled: boolean?,
	--- Max monsters spawned per passive tick (clamped by free slots). Defaults to packSizeMax.
	spawnTopUpPerTickMax: number?,
}

local parent = script.Parent

local sources: { ZoneDef } = {
	require(parent:WaitForChild("zone_forest_1")) :: ZoneDef,
}

local defs: { ZoneDef } = sources
local byId: { [string]: ZoneDef } = {}
local byZoneId: { [string]: ZoneDef } = {}
for _, def in defs do
	byId[def.id] = def
	byZoneId[def.zoneId] = def
end

local function get(id: string): ZoneDef?
	return byId[id]
end

local function getByZoneId(zoneId: string): ZoneDef?
	return byZoneId[zoneId]
end

local function allIds(): { string }
	local ids = table.create(#defs)
	for i, def in defs do
		ids[i] = def.id
	end
	return ids
end

return {
	DEFS = defs,
	get = get,
	getByZoneId = getByZoneId,
	allIds = allIds,
}
