--[[
	ZoneEncounterDirector: register encounter anchors, engage replication, world tick.

	Tags: **`battleradius`** (preferred) and legacy **`battle`** both register the same way.
	Zone defs categorize monsters + pack rules; world anchors only carry `ZoneId` + geometry.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local TotemRegistry = require(script.Parent:WaitForChild("TotemRegistry"))
local TotemLogic = require(script.Parent:WaitForChild("TotemLogic"))
local TotemBattleMutator = require(script.Parent:WaitForChild("TotemBattleMutator"))

--- Preferred CollectionService tag for encounter anchors; `battle` kept for older Studio maps.
local BATTLERADIUS_WORLD_TAG = "battleradius"
local LEGACY_BATTLE_WORLD_TAG = "battle"

local ZoneEncounterDirector = {}

local engageStateByPlayer: { [Player]: any } = {}
local engageRemote: RemoteEvent? = nil
local lastEvalAt = 0
local EVAL_PERIOD = 0.25

local function getRemote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(name) :: RemoteEvent
end

local function hookBattleradiusAnchorCleanup(taggedRoot: Instance)
	taggedRoot.Destroying:Connect(function()
		TotemRegistry.unregisterByTaggedRoot(taggedRoot)
	end)
end

local function registerTaggedBattleradiusAnchor(inst: Instance)
	local sid = TotemRegistry.register(inst)
	if sid then
		hookBattleradiusAnchorCleanup(inst)
	end
end

local function buildPlayerEngageState(player: Player): any
	local all = TotemRegistry.getAllRecords()
	local gathered = TotemLogic.gatherAllEngageTargetsSorted(player, nil, all)
	local nearestSpawnTotem = TotemLogic.findNearestTotemEligibleForSpawn(player, nil, all)
	local canSpawnHere = nearestSpawnTotem ~= nil
		and nearestSpawnTotem.totemPart ~= nil
		and nearestSpawnTotem.totemPart.Parent ~= nil
	local engageReady = (#gathered > 0) or canSpawnHere
	if not engageReady then
		return { engageReady = false }
	end
	local focusRec = if #gathered > 0 then gathered[1].sourceRec else nearestSpawnTotem
	if not focusRec then
		return { engageReady = false }
	end
	local ids: { string } = {}
	local nearest = gathered[1]
	for _, row in gathered do
		table.insert(ids, row.battleTargetId)
	end
	return {
		engageReady = true,
		zoneId = focusRec.zoneDef.zoneId,
		totemSpawnId = focusRec.spawnId,
		nearestBattleTargetId = if nearest then nearest.battleTargetId else nil,
		nearestMonsterId = if nearest then nearest.monsterId else nil,
		candidateTargetIds = if #ids > 0 then ids else nil,
		candidateCount = #ids,
		canSpawnHere = canSpawnHere,
	}
end

local function maybePushState(player: Player, state: any)
	local prev = engageStateByPlayer[player]
	if prev
		and prev.engageReady == state.engageReady
		and prev.zoneId == state.zoneId
		and prev.nearestBattleTargetId == state.nearestBattleTargetId
		and prev.candidateCount == state.candidateCount
		and prev.totemSpawnId == state.totemSpawnId
		and prev.canSpawnHere == state.canSpawnHere
	then
		return
	end
	engageStateByPlayer[player] = state
	if engageRemote then
		engageRemote:FireClient(player, state)
	end
end

function ZoneEncounterDirector.getEngageState(player: Player): any
	return engageStateByPlayer[player]
end

function ZoneEncounterDirector.spawnEncounterForPlayer(player: Player, requestedZoneId: string?): any?
	local now = os.clock()
	local payload = TotemLogic.resolveEncounterForEngage(player, requestedZoneId, now)
	if not payload then
		return nil
	end
	return {
		zoneId = payload.zoneId,
		targetIds = payload.targetIds,
		monsterId = payload.monsterId,
		totemSpawnId = payload.totemSpawnId,
	}
end

function ZoneEncounterDirector.getZoneIdByTargetId(targetId: string): string?
	return TotemBattleMutator.getZoneIdByTargetId(targetId)
end

function ZoneEncounterDirector.isPlayerWithinZoneRange(player: Player, zoneId: string, tetherEnemyTargetIds: { string }?): boolean
	local all = TotemRegistry.getAllRecords()
	if tetherEnemyTargetIds and #tetherEnemyTargetIds > 0 then
		local set: { [string]: boolean } = {}
		for _, tid in tetherEnemyTargetIds do
			set[tid] = true
		end
		if TotemLogic.playerWithinBreakOfTargetIds(player, zoneId, set, all) then
			return true
		end
	end
	local foundAny = false
	for _, rec in all do
		if rec.zoneDef.zoneId == zoneId then
			foundAny = true
			local dist = TotemLogic.playerDistanceToTotem(player, rec)
			if dist and dist <= rec.zoneDef.breakDistance then
				return true
			end
		end
	end
	if not foundAny then
		return true
	end
	return false
end

function ZoneEncounterDirector.markTargetsInSession(targetIds: { string }, sessionId: string)
	TotemBattleMutator.markTargetsInSession(targetIds, sessionId)
end

function ZoneEncounterDirector.clearTargetsSession(targetIds: { string }, sessionId: string)
	TotemBattleMutator.clearTargetsSession(targetIds, sessionId)
end

function ZoneEncounterDirector.markTargetsPendingEscape(targetIds: { string }, delaySec: number, sessionId: string?)
	TotemBattleMutator.markTargetsPendingEscape(targetIds, delaySec, sessionId)
end

function ZoneEncounterDirector.destroyTargets(targetIds: { string }, sessionId: string?)
	TotemBattleMutator.destroyTargets(targetIds, sessionId)
end

function ZoneEncounterDirector.start()
	engageRemote = getRemote("BattleEngageStateUpdated")
	for _, inst in CollectionService:GetTagged(BATTLERADIUS_WORLD_TAG) do
		registerTaggedBattleradiusAnchor(inst)
	end
	for _, inst in CollectionService:GetTagged(LEGACY_BATTLE_WORLD_TAG) do
		registerTaggedBattleradiusAnchor(inst)
	end
	CollectionService:GetInstanceAddedSignal(BATTLERADIUS_WORLD_TAG):Connect(registerTaggedBattleradiusAnchor)
	CollectionService:GetInstanceAddedSignal(LEGACY_BATTLE_WORLD_TAG):Connect(registerTaggedBattleradiusAnchor)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, rec in TotemRegistry.getAllRecords() do
			TotemLogic.stepTotemRecord(rec, now)
		end
		if now - lastEvalAt < EVAL_PERIOD then
			return
		end
		lastEvalAt = now
		for _, p in Players:GetPlayers() do
			maybePushState(p, buildPlayerEngageState(p))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		engageStateByPlayer[player] = nil
	end)
end

return ZoneEncounterDirector
