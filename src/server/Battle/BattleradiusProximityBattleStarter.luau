--!strict
--[[
	When players enter `BattleradiusProximityBattleConfig.activationRadiusStuds` of the same
	live encounter anchor (`battleradius` or legacy `battle` tag), pick a single winner:
	closest HRP to anchor, tie-break lower UserId.
	Server spawns the pack for that record only, starts the battle session for the winner,
	then `BattleradiusProximityRaceResult` :FireAllClients (race summary) and
	`BattleradiusProximityWinnerBattle` :FireClient(winner, snapshot) to mount UI.

	Skips instances tagged with attribute `MocktestBattleRadius` (mock pillars use mocktest-only flow).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local totemEncounterFolder = script.Parent:WaitForChild("TotemEncounter")
local TotemRegistry = require(totemEncounterFolder:WaitForChild("TotemRegistry"))
local TotemLogic = require(totemEncounterFolder:WaitForChild("TotemLogic"))
local ProximityBattleBridge = require(script.Parent:WaitForChild("ProximityBattleBridge"))
local ProximityConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("BattleradiusProximityBattleConfig"))

local function getRemote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(name) :: RemoteEvent
end

export type ContenderRow = {
	player: Player,
	dist: number,
}

local function collectContendersForRecord(rec: any, radius: number): { ContenderRow }
	local out: { ContenderRow } = {}
	local isInBattle = ProximityBattleBridge.isPlayerInBattle
	if not isInBattle then
		return out
	end
	for _, player in Players:GetPlayers() do
		if isInBattle(player) then
			continue
		end
		local d = TotemLogic.playerDistanceToTotem(player, rec)
		if d and d <= radius then
			table.insert(out, { player = player, dist = d })
		end
	end
	table.sort(out, function(a, b)
		if a.dist ~= b.dist then
			return a.dist < b.dist
		end
		return a.player.UserId < b.player.UserId
	end)
	return out
end

local keepJanitor: any = nil
local lastEvalClock = 0

local BattleradiusProximityBattleStarter = {}

function BattleradiusProximityBattleStarter.start()
	if keepJanitor or not ProximityConfig.enabled then
		return
	end
	local janitor = Janitor.new()
	keepJanitor = janitor

	janitor:Add(
		RunService.Heartbeat:Connect(function()
			if not ProximityConfig.enabled then
				return
			end
			local tryStart = ProximityBattleBridge.tryStartSessionFromRadiusSpawn
			local buildSnap = ProximityBattleBridge.buildSnapshotForWinner
			if not tryStart or not buildSnap or not ProximityBattleBridge.isPlayerInBattle then
				return
			end
			local now = os.clock()
			if now - lastEvalClock < ProximityConfig.evaluationPeriodSec then
				return
			end
			lastEvalClock = now
			local radius = ProximityConfig.activationRadiusStuds

			for _, rec in TotemRegistry.getAllRecords() do
				local root = rec.taggedRoot
				if not root or not root.Parent then
					continue
				end
				if root:GetAttribute("MocktestBattleRadius") == true then
					continue
				end
				if not rec.totemPart or not rec.totemPart.Parent then
					continue
				end
				local contenders = collectContendersForRecord(rec, radius)
				if #contenders == 0 then
					continue
				end
				local contenderUserIds: { number } = {}
				for _, row in contenders do
					table.insert(contenderUserIds, row.player.UserId)
				end
				local payload: any = nil
				local winner: Player? = nil
				for _, row in contenders do
					local tryPayload = TotemLogic.resolveFreshSpawnForSpawnRecord(row.player, rec, radius)
					if tryPayload then
						payload = tryPayload
						winner = row.player
						break
					end
				end
				if not payload or not winner then
					continue
				end
				local hint = {
					requestedBattleTargetId = payload.targetIds[1],
					requestedMonsterId = payload.monsterId,
					requestedTargetIds = payload.targetIds,
					requestedZoneId = payload.zoneId,
				}
				local sessionId = tryStart(winner, payload.monsterId, hint)
				if not sessionId or sessionId == "" then
					continue
				end
				local snap = buildSnap(sessionId, winner)
				getRemote("BattleradiusProximityRaceResult"):FireAllClients({
					spawnId = payload.totemSpawnId,
					winnerUserId = winner.UserId,
					contenderUserIds = contenderUserIds,
					battleSessionId = sessionId,
					encounterMonsterId = payload.monsterId,
				})
				if snap then
					getRemote("BattleradiusProximityWinnerBattle"):FireClient(winner, {
						encounterMonsterId = payload.monsterId,
						initialBattleSnapshot = snap,
					})
				end
			end
		end),
		"Disconnect"
	)
end

return BattleradiusProximityBattleStarter
