--[[
	Coin: server-side coin logic.
	- JumpForCoins: grant 50 coins per jump (with cooldown)
	- GetCoins: return current coin count
	- CoinsUpdated: fire to client when coins change
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local JumpCoin = require(Shared:WaitForChild("JumpCoin"))
local JumpCoinDebug = require(Shared:WaitForChild("JumpCoin"):WaitForChild("DebugLog"))
local CoinConfig = require(script.Parent.Parent.Parent:WaitForChild("config"):WaitForChild("CoinConfig"))

local COOLDOWN_SEC = CoinConfig.JumpCooldownSec
local JUMP_BONUS = CoinConfig.JumpBonus

assert(type(COOLDOWN_SEC) == "number" and COOLDOWN_SEC >= 0, "[Coin] CoinConfig.JumpCooldownSec must be a number >= 0")
assert(type(JUMP_BONUS) == "number" and JUMP_BONUS > 0, "[Coin] CoinConfig.JumpBonus must be a number > 0")

local COINS_UPDATED_NAME = "CoinsUpdated"
local GET_COINS_NAME = "GetCoins"
local JUMP_FOR_COINS_NAME = "JumpForCoins"
local GET_COINS_WAIT_TIMEOUT_SEC = 10

local lastJumpTime: { [Player]: number } = {}

local function fireCoinsToPlayer(player: Player, coins: number)
	local remote = ReplicatedStorage:FindFirstChild(COINS_UPDATED_NAME)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, coins)
	end
end

local function tryGrantJump(player: Player, Profiles: { [Player]: any })
	local profile = Profiles[player]
	if not profile then
		JumpCoinDebug.profileNilInCallback(player)
		return
	end
	local now = os.clock()
	local newLastJump, granted =
		JumpCoin.handleJump(profile, lastJumpTime[player], now, COOLDOWN_SEC, JUMP_BONUS)
	JumpCoinDebug.handleJumpResult(player, lastJumpTime[player], now, granted, granted and profile.Data.Coins or nil)
	if granted then
		lastJumpTime[player] = newLastJump
		fireCoinsToPlayer(player, profile.Data.Coins)
		JumpCoinDebug.coinsFiredToClient(player, profile.Data.Coins)
	end
end

local Coin = {}

--- Wire remotes and connect to Profiles. Call from ProfileService after profile setup.
function Coin.start(Profiles: { [Player]: any })
	JumpCoinDebug.configure(COOLDOWN_SEC, JUMP_BONUS)
	JumpCoinDebug.startup()

	local coinsUpdated = ReplicatedStorage:FindFirstChild(COINS_UPDATED_NAME)
	local getCoins = ReplicatedStorage:FindFirstChild(GET_COINS_NAME)
	local jumpForCoins = ReplicatedStorage:FindFirstChild(JUMP_FOR_COINS_NAME)
	if not coinsUpdated or not getCoins or not jumpForCoins then
		warn("[Coin] Coins/JumpForCoins remotes not found (see Remotes/init.luau)")
		return
	end

	jumpForCoins.OnServerEvent:Connect(function(player: Player)
		JumpCoinDebug.jumpRequestReceived(player)
		tryGrantJump(player, Profiles)
	end)

	getCoins.OnServerInvoke = function(requestingPlayer: Player)
		local deadline = os.clock() + GET_COINS_WAIT_TIMEOUT_SEC
		while requestingPlayer:IsDescendantOf(game) and os.clock() < deadline do
			local profile = Profiles[requestingPlayer]
			if profile then
				return profile.Data.Coins or 0
			end
			task.wait()
		end
		return nil
	end
end

--- Fire initial coin count when profile loads. Call from ProfileService.
function Coin.onProfileLoaded(player: Player, profile: any)
	fireCoinsToPlayer(player, profile.Data.Coins or 0)
end

--- Clear per-player state when player leaves. Call from ProfileService.
function Coin.onPlayerRemoving(player: Player)
	lastJumpTime[player] = nil
end

return Coin
