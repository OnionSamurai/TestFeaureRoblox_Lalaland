--[[
	Totem encounter: spawn slots, world tick (patrol / prune / pillar), engage queries, spawn resolution,
	and “fleeing mob near anchor” spawn suppression. Keeps TotemEncounter small: Registry + Logic + Mutator + Director.
]]

local EngageByRadius = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("EngageByRadius"))
local PackRuntime = require(script.Parent.Parent:WaitForChild("PackRuntime"))
local PatrolRandom = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("PatrolRandom"))
local TotemRegistry = require(script.Parent:WaitForChild("TotemRegistry"))

-- Verbose server logs for engage resolution. Set true while debugging.
local DEBUG_TOTEM_PILLAR = false

local function pillarDebug(msg: string)
	if DEBUG_TOTEM_PILLAR then
		print("[TotemPillar]", msg)
	end
end

local TotemLogic = {}

-- ——— Occupancy (also used by TotemBattleMutator) ———

function TotemLogic.countAliveRuntimes(rec: any): number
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

function TotemLogic.spawnSlotsRemaining(rec: any): number
	return math.max(0, rec.zoneDef.maxAlive - TotemLogic.countAliveRuntimes(rec))
end

function TotemLogic.pruneDestroyedRuntimes(rec: any)
	local nextPacks: { any } = {}
	for _, pack in rec.packs do
		local nextRuntimes: { any } = {}
		for _, rt in pack.monsterRuntimes do
			if rt.host and rt.host:IsDescendantOf(workspace) then
				table.insert(nextRuntimes, rt)
			else
				rt:destroy()
			end
		end
		pack.monsterRuntimes = nextRuntimes
		if #nextRuntimes > 0 then
			table.insert(nextPacks, pack)
		end
	end
	rec.packs = nextPacks
end

function TotemLogic.releaseExpiredEscapingRuntimes(rec: any, now: number)
	for _, pack in rec.packs do
		for _, rt in pack.monsterRuntimes do
			if rt.escapeAt and now >= rt.escapeAt then
				if rt.host and rt.host.Parent then
					rt.host:Destroy()
				end
			end
		end
	end
	TotemLogic.pruneDestroyedRuntimes(rec)
end

-- ——— Geometry / engage ———

function TotemLogic.totemAnchorPosition(rec: any): Vector3?
	if rec.totemPart and rec.totemPart.Parent then
		return rec.totemPart.Position
	end
	if typeof(rec.anchorWorldPosition) == "Vector3" then
		return rec.anchorWorldPosition
	end
	return nil
end

local function fleeSuppressRadiusStuds(rec: any): number
	local z = rec.zoneDef
	local explicit = z.totemFleeSuppressRadius
	if typeof(explicit) == "number" and explicit > 0 then
		return explicit
	end
	local patrol = if typeof(z.patrolRadius) == "number" then z.patrolRadius else 18
	return math.max(patrol * 2, 28)
end

--- Fleeing / on-surface mobs within this radius of the totem anchor block new spawns from that totem.
function TotemLogic.isTotemSpawnSuppressedByFleeingNear(rec: any): boolean
	local anchor = TotemLogic.totemAnchorPosition(rec)
	if not anchor then
		return false
	end
	local R = fleeSuppressRadiusStuds(rec)
	for _, pack in rec.packs do
		for _, rt in pack.monsterRuntimes do
			if TotemLogic.runtimeIsOnSurface(rt) and rt.host and rt.host:IsDescendantOf(workspace) then
				if (rt.host.Position - anchor).Magnitude <= R then
					return true
				end
			end
		end
	end
	return false
end

function TotemLogic.playerDistanceToTotem(player: Player, rec: any): number?
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return nil
	end
	local anchor = TotemLogic.totemAnchorPosition(rec)
	if not anchor then
		return nil
	end
	return (hrp.Position - anchor).Magnitude
end

function TotemLogic.isRuntimeEligibleForEngage(rt: any): boolean
	return rt.host ~= nil and rt.host:IsDescendantOf(workspace) and not rt.inSession
end

function TotemLogic.runtimeIsOnSurface(rt: any): boolean
	return not rt.inSession and rt.escapeAt ~= nil
end

function TotemLogic.availableRuntimesForTotem(rec: any): { any }
	local out: { any } = {}
	for _, pack in rec.packs do
		for _, rt in pack.monsterRuntimes do
			if TotemLogic.isRuntimeEligibleForEngage(rt) then
				table.insert(out, rt)
			end
		end
	end
	return out
end

export type GatheredEngageRowGlobal = {
	battleTargetId: string,
	monsterId: string,
	dist: number,
	onSurface: boolean,
	sourceRec: any,
}

--- Escaping monsters: per-monster engage range only; others need totem activation + engage range.
function TotemLogic.gatherAllEngageTargetsSorted(
	player: Player,
	requestedZoneId: string?,
	registryList: { any }
): { GatheredEngageRowGlobal }
	local gathered: { GatheredEngageRowGlobal } = {}
	local players = { player }
	for _, rec in registryList do
		if requestedZoneId and requestedZoneId ~= "" and rec.zoneDef.zoneId ~= requestedZoneId then
			continue
		end
		local distToAnchor = TotemLogic.playerDistanceToTotem(player, rec)
		local inActivation = distToAnchor ~= nil and distToAnchor <= rec.zoneDef.activationDistance
		for _, rt in TotemLogic.availableRuntimesForTotem(rec) do
			local rows = EngageByRadius.collectCandidates(rt, players)
			if #rows > 0 then
				local surf = TotemLogic.runtimeIsOnSurface(rt)
				if surf or inActivation then
					table.insert(gathered, {
						battleTargetId = rt.battleTargetId,
						monsterId = rt.monsterId,
						dist = rows[1].distance,
						onSurface = surf,
						sourceRec = rec,
					})
				end
			end
		end
	end
	table.sort(gathered, function(a, b)
		if a.onSurface ~= b.onSurface then
			return a.onSurface
		end
		return a.dist < b.dist
	end)
	return gathered
end

function TotemLogic.playerWithinBreakOfTargetIds(
	player: Player,
	zoneId: string,
	targetSet: { [string]: boolean },
	registryList: { any }
): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	for _, rec in registryList do
		if rec.zoneDef.zoneId ~= zoneId then
			continue
		end
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if targetSet[rt.battleTargetId] and rt.host and rt.host:IsDescendantOf(workspace) then
					if (hrp.Position - rt.host.Position).Magnitude <= rec.zoneDef.breakDistance then
						return true
					end
				end
			end
		end
	end
	return false
end

--- Nearest totem in activation range (UI / distance); ignores flee suppression.
function TotemLogic.findNearestTotemInActivation(player: Player, requestedZoneId: string?, registryList: { any }): any?
	local nearest: any = nil
	local nearestDist = math.huge
	for _, rec in registryList do
		if requestedZoneId and requestedZoneId ~= "" and rec.zoneDef.zoneId ~= requestedZoneId then
			continue
		end
		local dist = TotemLogic.playerDistanceToTotem(player, rec)
		if dist and dist <= rec.zoneDef.activationDistance and dist < nearestDist then
			nearestDist = dist
			nearest = rec
		end
	end
	return nearest
end

--- Nearest totem where the player may start a **new** pack spawn (not while fleeing mobs crowd the anchor).
function TotemLogic.findNearestTotemEligibleForSpawn(player: Player, requestedZoneId: string?, registryList: { any }): any?
	local nearest: any = nil
	local nearestDist = math.huge
	for _, rec in registryList do
		if requestedZoneId and requestedZoneId ~= "" and rec.zoneDef.zoneId ~= requestedZoneId then
			continue
		end
		if TotemLogic.isTotemSpawnSuppressedByFleeingNear(rec) then
			continue
		end
		local dist = TotemLogic.playerDistanceToTotem(player, rec)
		if dist and dist <= rec.zoneDef.activationDistance and dist < nearestDist then
			nearestDist = dist
			nearest = rec
		end
	end
	return nearest
end

-- ——— Spawn resolution ———

export type EncounterPayload = {
	zoneId: string,
	targetIds: { string },
	monsterId: string?,
	totemSpawnId: string,
}

local function payloadFromRows(rows: { any }, predicate: (any) -> boolean): EncounterPayload?
	local first: any = nil
	for _, row in rows do
		if predicate(row) then
			first = row
			break
		end
	end
	if not first then
		return nil
	end
	local spawnKey = first.sourceRec.spawnId
	local ids: { string } = {}
	local monsterId: string? = nil
	for _, row in rows do
		if predicate(row) and row.sourceRec.spawnId == spawnKey then
			table.insert(ids, row.battleTargetId)
			if not monsterId then
				monsterId = row.monsterId
			end
		end
	end
	if #ids < 1 then
		return nil
	end
	return {
		zoneId = first.sourceRec.zoneDef.zoneId,
		targetIds = ids,
		monsterId = monsterId,
		totemSpawnId = spawnKey,
	}
end

function TotemLogic.resolveEncounterForEngage(player: Player, requestedZoneId: string?, _now: number): EncounterPayload?
	local all = TotemRegistry.getAllRecords()
	local gathered = TotemLogic.gatherAllEngageTargetsSorted(player, requestedZoneId, all)

	local esc = payloadFromRows(gathered, function(row)
		return row.onSurface
	end)
	if esc then
		pillarDebug(
			("resolveEngage %s → path=ESCAPING re-engage (no new pack). totemSpawnId=%s targets=%d"):format(
				player.Name,
				esc.totemSpawnId,
				#esc.targetIds
			)
		)
		return esc
	end

	local beneath = payloadFromRows(gathered, function(row)
		return not row.onSurface
	end)
	if beneath then
		pillarDebug(
			("resolveEngage %s → path=BENEATH re-engage (no new pack). totemSpawnId=%s targets=%d")
				:format(player.Name, beneath.totemSpawnId, #beneath.targetIds)
		)
		return beneath
	end

	local rec = TotemLogic.findNearestTotemEligibleForSpawn(player, requestedZoneId, all)
	if not rec then
		pillarDebug(
			("resolveEngage %s → no totem eligible for spawn (in range + not flee-suppressed + slots). gatheredMobs=%d"):format(
				player.Name,
				#gathered
			)
		)
		return nil
	end
	local slots = TotemLogic.spawnSlotsRemaining(rec)
	if slots <= 0 then
		pillarDebug(
			("resolveEngage %s → totem %s has no spawn slots (maxAlive full)"):format(player.Name, rec.spawnId)
		)
		return nil
	end
	local totemPart = rec.totemPart
	if not totemPart or not totemPart.Parent then
		return nil
	end
	local minPick = math.max(1, math.min(rec.zoneDef.packSizeMin, 4))
	local maxPick = math.max(minPick, math.min(rec.zoneDef.packSizeMax, 4))
	local count = math.min(slots, math.random(minPick, maxPick))
	local pack = PackRuntime.spawn(rec.zoneDef, totemPart, count, rec.spawnId)
	table.insert(rec.packs, pack)
	local ids: { string } = {}
	local monsterId: string? = nil
	for _, rt in pack.monsterRuntimes do
		table.insert(ids, rt.battleTargetId)
		if not monsterId then
			monsterId = rt.monsterId
		end
	end
	local taggedRoot = rec.taggedRoot
	if taggedRoot and taggedRoot.Parent then
		pillarDebug(
			("resolveEngage %s → path=FRESH_SPAWN totem=%s packSize=%d destroying totem instance now (registry keeps ghost record for mobs)"):format(
				player.Name,
				rec.spawnId,
				#ids
			)
		)
		taggedRoot:Destroy()
	end
	return {
		zoneId = rec.zoneDef.zoneId,
		targetIds = ids,
		monsterId = monsterId,
		totemSpawnId = rec.spawnId,
	}
end

-- ——— World tick ———

local function syncTotemSpawnEnabledAttribute(rec: any)
	local root = rec.taggedRoot
	if not root or not root.Parent then
		return
	end
	local suppressed = TotemLogic.isTotemSpawnSuppressedByFleeingNear(rec)
	rec.spawnSuppressedByFlee = suppressed
	root:SetAttribute("TotemSpawnEnabled", not suppressed)
end

function TotemLogic.stepTotemRecord(rec: any, now: number)
	TotemLogic.releaseExpiredEscapingRuntimes(rec, now)
	TotemLogic.pruneDestroyedRuntimes(rec)
	for _, pack in rec.packs do
		for _, rt in pack.monsterRuntimes do
			PatrolRandom.update(rt, now)
		end
	end
	TotemLogic.pruneDestroyedRuntimes(rec)
	syncTotemSpawnEnabledAttribute(rec)
	-- After totem visual was destroyed on spawn, drop registry row once no hosts / packs remain.
	if not rec.taggedRoot and TotemLogic.countAliveRuntimes(rec) == 0 and #rec.packs == 0 then
		TotemRegistry.remove(rec.spawnId)
	end
end

return TotemLogic
