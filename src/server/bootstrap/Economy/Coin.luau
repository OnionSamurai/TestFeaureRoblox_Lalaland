--[[
	Coin: server-side coin balance.
	- GetCoins: return current coin count
	- CoinsUpdated: fire to client when coins change
	- addCoins: grant from gameplay (e.g. monster kills); mutates profile.Data and notifies client
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local COINS_UPDATED_NAME = "CoinsUpdated"
local GET_COINS_NAME = "GetCoins"
local GET_COINS_WAIT_TIMEOUT_SEC = 10

local function setLeaderstatGold(player: Player, coins: number)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local gold = ls:FindFirstChild("Gold")
	if gold and gold:IsA("IntValue") then
		gold.Value = math.max(0, math.floor(coins))
	end
end

local function addCoinsToData(data: { Coins: number? }, amount: number): number
	if type(amount) ~= "number" or amount <= 0 then
		error("[Coin] addCoinsToData: amount must be a positive number", 2)
	end
	if data.Coins == nil then
		data.Coins = 0
	end
	data.Coins += amount
	return data.Coins
end

local function fireCoinsToPlayer(player: Player, coins: number)
	local remote = ReplicatedStorage:FindFirstChild(COINS_UPDATED_NAME)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, coins)
	end
end

local ProfilesRef: { [Player]: any }? = nil

local Coin = {}

--- Grant coins from authoritative gameplay. Mutates profile.Data.Coins and fires CoinsUpdated.
function Coin.addCoins(player: Player, profile: any, amount: number)
	if type(amount) ~= "number" or amount <= 0 then
		return
	end
	local total = addCoinsToData(profile.Data, amount)
	setLeaderstatGold(player, total)
	fireCoinsToPlayer(player, total)
end

--- Wire remotes and connect to Profiles. Call from ProfileService after profile setup.
function Coin.start(Profiles: { [Player]: any })
	ProfilesRef = Profiles

	local coinsUpdated = ReplicatedStorage:FindFirstChild(COINS_UPDATED_NAME)
	local getCoins = ReplicatedStorage:FindFirstChild(GET_COINS_NAME)
	if not coinsUpdated or not getCoins then
		warn("[Coin] Coins remotes not found (see Remotes/init.luau)")
		return
	end

	getCoins.OnServerInvoke = function(requestingPlayer: Player)
		local deadline = os.clock() + GET_COINS_WAIT_TIMEOUT_SEC
		local P = ProfilesRef
		while requestingPlayer:IsDescendantOf(game) and os.clock() < deadline do
			if P then
				local profile = P[requestingPlayer]
				if profile then
					return profile.Data.Coins or 0
				end
			end
			task.wait()
		end
		return nil
	end
end

--- Fire initial coin count when profile loads. Call from ProfileService.
function Coin.onProfileLoaded(player: Player, profile: any)
	local coins = profile.Data.Coins or 0
	setLeaderstatGold(player, coins)
	fireCoinsToPlayer(player, coins)
end

--- Clear per-player state when player leaves. Call from ProfileService.
function Coin.onPlayerRemoving(_player: Player) end

return Coin
