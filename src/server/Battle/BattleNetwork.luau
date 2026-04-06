--[[
	Battle test remotes, per-player BattleSessionMock, Heartbeat replication.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local BattleSessionMock = require(script.Parent:WaitForChild("BattleSessionMock"))
local MockCardCatalog = require(script.Parent:WaitForChild("MockCardCatalog"))
local MockPlayerSheet = require(script.Parent:WaitForChild("MockPlayerSheet"))

local PUSH_INTERVAL = 0.12
local PLAY_COOLDOWN = 0.15

local catalog = MockCardCatalog
local sessions: { [Player]: any } = {}
local sincePush: { [Player]: number } = {}
local lastPlayAt: { [Player]: number } = {}
local _keepJanitor: any = nil

local function getRemote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(name) :: RemoteEvent
end

local function destroySession(player: Player)
	local s = sessions[player]
	if s then
		s:destroy()
	end
	sessions[player] = nil
	sincePush[player] = nil
end

local function startSession(player: Player)
	destroySession(player)
	local session = BattleSessionMock.new(player, catalog, MockPlayerSheet.DEFAULT)
	sessions[player] = session
	sincePush[player] = PUSH_INTERVAL
	local multipliers = session:getRewardMultipliers()
	print(
		"[BattleNetwork] reward multipliers",
		player.Name,
		("gold=%.2f exp=%.2f"):format(multipliers.goldGain, multipliers.expGain)
	)

	local battleStateUpdated = getRemote("BattleStateUpdated")
	-- Opening hand + starters: see BattleSessionMock + Devlog Battle-Starter-Tuning.md
	battleStateUpdated:FireClient(player, session:buildSnapshot())
end

local function pushIfNeeded(player: Player, session: any, dt: number, seqBefore: number)
	sincePush[player] = (sincePush[player] or 0) + dt
	local due = sincePush[player] >= PUSH_INTERVAL
	if session.seq ~= seqBefore or due then
		if due then
			sincePush[player] = 0
		end
		getRemote("BattleStateUpdated"):FireClient(player, session:buildSnapshot())
	end
end

local function start()
	local janitor = Janitor.new()

	local battleEnterTest = getRemote("BattleEnterTest")
	local battleExitTest = getRemote("BattleExitTest")
	local battlePlayCard = getRemote("BattlePlayCard")
	local battleStateUpdated = getRemote("BattleStateUpdated")

	janitor:Add(
		battleEnterTest.OnServerEvent:Connect(function(player: Player)
			startSession(player)
		end),
		"Disconnect"
	)

	janitor:Add(
		battleExitTest.OnServerEvent:Connect(function(player: Player)
			destroySession(player)
		end),
		"Disconnect"
	)

	janitor:Add(
		battlePlayCard.OnServerEvent:Connect(function(player: Player, requestId: any, cardInstanceId: any, targetName: any)
			if typeof(requestId) ~= "string" or typeof(cardInstanceId) ~= "string" or typeof(targetName) ~= "string" then
				return
			end
			local now = os.clock()
			local last = lastPlayAt[player]
			if last and now - last < PLAY_COOLDOWN then
				return
			end
			lastPlayAt[player] = now

			local session = sessions[player]
			if not session or session.destroyed then
				return
			end

			local result = session:tryPlayCard(cardInstanceId, targetName)
			if result.ok then
				battleStateUpdated:FireClient(player, session:buildSnapshot())
			else
				warn("[BattleNetwork] play rejected:", player.Name, result.reason, requestId)
			end
		end),
		"Disconnect"
	)

	janitor:Add(
		RunService.Heartbeat:Connect(function(dt: number)
			for player, session in pairs(sessions) do
				if not session.destroyed then
					local seqBefore = session.seq
					session:update(dt)
					pushIfNeeded(player, session, dt, seqBefore)
				end
			end
		end),
		"Disconnect"
	)

	janitor:Add(
		Players.PlayerRemoving:Connect(function(player: Player)
			destroySession(player)
			lastPlayAt[player] = nil
		end),
		"Disconnect"
	)

	_keepJanitor = janitor
end

return {
	start = start,
}
