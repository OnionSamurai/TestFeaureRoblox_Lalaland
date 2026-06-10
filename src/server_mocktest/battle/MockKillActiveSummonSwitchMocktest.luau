--!strict
--[[
	MOCKTEST (temporary): **K** — KO the **active** summon in battle and run the real death-promote path
	(`recoverActiveSummonIfDeadAfterDamage` → `SummonEquipService.trySwitchActiveEntity`).

	Requires an active battle session (owner only). Pushes `BattleStateUpdated` immediately so HUD/orb
	catch up without waiting for the next snapshot tick.

	Disable: `Workspace.Mocktest_ActiveSummonKillSwitch` = false (see `MocktestPolicy`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local REMOTE_NAME = "MocktestKillActiveSummonSwitch"
local COOLDOWN_SEC = 0.35

local lastAtByPlayer: { [Player]: number } = {}

type BattleDeps = {
	ProximityBattleBridge: any,
	SummonWorldVisuals: any,
}

local battleDeps: BattleDeps? = nil

local function getBattleDeps(): BattleDeps
	if battleDeps then
		return battleDeps
	end
	local serverRoot = ServerScriptService:WaitForChild("Server")
	battleDeps = {
		ProximityBattleBridge = require(serverRoot:WaitForChild("Battle"):WaitForChild("ProximityBattleBridge")),
		SummonWorldVisuals = require(serverRoot:WaitForChild("Battle"):WaitForChild("SummonWorldVisuals")),
	}
	return battleDeps
end

local function battleSessionEligibleForDeferredSwitchBurst(session: any): boolean
	local ai = session.activeSummonEntityId
	if typeof(ai) ~= "string" or ai == "" then
		return false
	end
	local row = session.summonById[ai]
	return row ~= nil and type(row.hpCurrent) == "number" and row.hpCurrent > 0
end

local function tryKillActiveSummonAndPromote(player: Player): (boolean, string)
	local deps = getBattleDeps()
	local ProximityBattleBridge = deps.ProximityBattleBridge
	local SummonWorldVisuals = deps.SummonWorldVisuals

	local getSession = ProximityBattleBridge.getBattleSessionForPlayer
	if not getSession then
		return false, "bridge_not_ready"
	end
	local session = getSession(player)
	if not session or session.destroyed then
		return false, "not_in_battle"
	end
	if session.player ~= player then
		return false, "not_owner"
	end

	local activeId = session.activeSummonEntityId
	if typeof(activeId) ~= "string" or activeId == "" then
		return false, "no_active_summon"
	end
	local row = session.summonById[activeId]
	if not row or type(row.hpCurrent) ~= "number" then
		return false, "no_active_row"
	end
	if row.hpCurrent <= 0 then
		return false, "already_dead"
	end

	row.hpCurrent = 0
	session:recoverActiveSummonIfDeadAfterDamage()

	local push = ProximityBattleBridge.pushBattleStateForPlayer
	if push then
		push(player)
	end

	SummonWorldVisuals.syncCompanionVisualNow(player)
	local mark = ProximityBattleBridge.markCompanionSwitchTransition
	if mark then
		local holdUntil = session._deathPromoteOrbPresentationAtServerTime
		local holdEnt = session._companionOrbHoldPresentSummonEntityId
		local nowTs = Workspace:GetServerTimeNow()
		local inDeathHoldFade = typeof(holdUntil) == "number"
			and typeof(holdEnt) == "string"
			and holdEnt ~= ""
			and nowTs < holdUntil
		mark(player, inDeathHoldFade == true, battleSessionEligibleForDeferredSwitchBurst(session))
	end

	return true, "ok"
end

local MockKillActiveSummonSwitchMocktest = {}

local _started = false

function MockKillActiveSummonSwitchMocktest.start()
	if _started then
		return
	end
	_started = true

	local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME)
	if not remote:IsA("RemoteEvent") then
		warn("[MockKillActiveSummonSwitchMocktest] Remote is not a RemoteEvent:", REMOTE_NAME)
		return
	end

	local janitor = Janitor.new()
	janitor:Add(
		(remote :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
			local now = os.clock()
			local prev = lastAtByPlayer[player]
			if prev and now - prev < COOLDOWN_SEC then
				return
			end
			lastAtByPlayer[player] = now

			local ok, reason = tryKillActiveSummonAndPromote(player)
			if not ok then
				warn(("[MockKillActiveSummonSwitchMocktest] %s: %s"):format(player.Name, reason))
			end
		end),
		"Disconnect"
	)

	janitor:Add(game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		lastAtByPlayer[player] = nil
	end), "Disconnect")

	print("[MockKillActiveSummonSwitchMocktest] loaded — press K in battle to KO active summon + auto-promote")
end

return MockKillActiveSummonSwitchMocktest
