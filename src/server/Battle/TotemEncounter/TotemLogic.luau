--[[
	Totem encounter: spawn slots, world tick (patrol / prune / pillar), engage queries, spawn resolution,
	and spawn resolution. Keeps TotemEncounter small: Registry + Logic + Mutator + Director.
]]

local EngageByRadius = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("EngageByRadius"))
local PackRuntime = require(script.Parent.Parent:WaitForChild("PackRuntime"))
local escape_burst_monster = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("escape_burst_monster"))
local FanPortalWander = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("FanPortalWander"))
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
			if rt.pendingDestroy ~= true and rt.host and rt.host:IsDescendantOf(workspace) then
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
				rt.janitor:Remove("patrolTween")
				escape_burst_monster.start(rt)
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
	return rt.pendingDestroy ~= true
		and rt.preSpawnComplete == true
		and rt.host ~= nil
		and rt.host:IsDescendantOf(workspace)
		and not rt.inSession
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
	sourceRec: any,
}

function TotemLogic.gatherAllEngageTargetsSorted(
	player: Player,
	requestedZoneId: string?,
	registryList: { any }
): { GatheredEngageRowGlobal }
	local gathered: { GatheredEngageRowGlobal } = {}
	local seenTarget: { [string]: boolean } = {}
	local players = { player }
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hrpPart = if hrp and hrp:IsA("BasePart") then hrp :: BasePart else nil

	for _, rec in registryList do
		if requestedZoneId and requestedZoneId ~= "" and rec.zoneDef.zoneId ~= requestedZoneId then
			continue
		end
		local distToAnchor = TotemLogic.playerDistanceToTotem(player, rec)
		local inActivation = distToAnchor ~= nil and distToAnchor <= rec.zoneDef.activationDistance
		if not inActivation then
			continue
		end
		for _, pack in rec.packs do
			local packTriggered = false
			for _, rt in pack.monsterRuntimes do
				if TotemLogic.isRuntimeEligibleForEngage(rt) then
					local rows = EngageByRadius.collectCandidates(rt, players)
					if #rows > 0 then
						packTriggered = true
						break
					end
				end
			end
			if not packTriggered then
				continue
			end
			for _, rt in pack.monsterRuntimes do
				if not TotemLogic.isRuntimeEligibleForEngage(rt) then
					continue
				end
				if seenTarget[rt.battleTargetId] then
					continue
				end
				seenTarget[rt.battleTargetId] = true
				local rows = EngageByRadius.collectCandidates(rt, players)
				local dist: number
				if #rows > 0 then
					dist = rows[1].distance
				elseif hrpPart then
					dist = EngageByRadius.minHrpDistanceToEngagePoint(rt, hrpPart.Position)
				else
					dist = math.huge
				end
				table.insert(gathered, {
					battleTargetId = rt.battleTargetId,
					monsterId = rt.monsterId,
					dist = dist,
					sourceRec = rec,
				})
			end
		end
	end
	table.sort(gathered, function(a, b)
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
				if targetSet[rt.battleTargetId] and rt.pendingDestroy ~= true and rt.host and rt.host:IsDescendantOf(workspace) then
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

--- Nearest totem where the player may start a new pack spawn.
function TotemLogic.findNearestTotemEligibleForSpawn(player: Player, requestedZoneId: string?, registryList: { any }): any?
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

-- ——— Spawn resolution ———

export type EncounterPayload = {
	zoneId: string,
	targetIds: { string },
	monsterId: string?,
	totemSpawnId: string,
}

local function payloadFromRows(rows: { any }): EncounterPayload?
	local first = rows[1]
	if not first then
		return nil
	end
	local spawnKey = first.sourceRec.spawnId
	local ids: { string } = {}
	local monsterId: string? = nil
	for _, row in rows do
		if row.sourceRec.spawnId == spawnKey then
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
	local existing = payloadFromRows(gathered)
	if existing then
		pillarDebug(
			("resolveEngage %s → path=EXISTING re-engage (no new pack). totemSpawnId=%s targets=%d")
				:format(player.Name, existing.totemSpawnId, #existing.targetIds)
		)
		return existing
	end

	local rec = TotemLogic.findNearestTotemEligibleForSpawn(player, requestedZoneId, all)
	if not rec then
		pillarDebug(
			("resolveEngage %s → no totem eligible for spawn (in range + slots). gatheredMobs=%d"):format(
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
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local slotRoot = if hrp and hrp:IsA("BasePart") then hrp else nil
	local minPick = math.max(1, math.min(rec.zoneDef.packSizeMin, 4))
	local maxPick = math.max(minPick, math.min(rec.zoneDef.packSizeMax, 4))
	local count = math.min(slots, math.random(minPick, maxPick))
	local pack = PackRuntime.spawn(rec.zoneDef, totemPart, count, rec.spawnId, slotRoot)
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

--- Fresh pack spawn from a **specific** registry record (pillar still alive). Used for battleradius
--- proximity activation with deterministic race winner — does not walk "nearest totem" globally.
function TotemLogic.resolveFreshSpawnForSpawnRecord(player: Player, rec: any, maxDistance: number): EncounterPayload?
	if not rec or not rec.totemPart or not rec.totemPart.Parent or not rec.taggedRoot or not rec.taggedRoot.Parent then
		return nil
	end
	local d = TotemLogic.playerDistanceToTotem(player, rec)
	if not d or d > maxDistance then
		return nil
	end
	local slots = TotemLogic.spawnSlotsRemaining(rec)
	if slots <= 0 then
		return nil
	end
	local totemPart = rec.totemPart
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local slotRoot = if hrp and hrp:IsA("BasePart") then hrp else nil
	local minPick = math.max(1, math.min(rec.zoneDef.packSizeMin, 4))
	local maxPick = math.max(minPick, math.min(rec.zoneDef.packSizeMax, 4))
	local count = math.min(slots, math.random(minPick, maxPick))
	local pack = PackRuntime.spawn(rec.zoneDef, totemPart, count, rec.spawnId, slotRoot)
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

function TotemLogic.stepTotemRecord(rec: any, now: number)
	TotemLogic.releaseExpiredEscapingRuntimes(rec, now)
	TotemLogic.pruneDestroyedRuntimes(rec)
	for _, pack in rec.packs do
		for _, rt in pack.monsterRuntimes do
			if rt.pendingDestroy ~= true then
				FanPortalWander.update(rt, now)
			end
		end
	end
	TotemLogic.pruneDestroyedRuntimes(rec)
	-- After totem visual was destroyed on spawn, drop registry row once no hosts / packs remain.
	if not rec.taggedRoot and TotemLogic.countAliveRuntimes(rec) == 0 and #rec.packs == 0 then
		TotemRegistry.remove(rec.spawnId)
	end
end

return TotemLogic
