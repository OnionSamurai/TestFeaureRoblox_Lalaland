--[[
	ProfileService bootstrap: loads player profiles.
	Delegates data logic to modules (Coin, Inventory, Stats, etc.).
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local JumpCoinDebug = require(Shared:WaitForChild("JumpCoin"):WaitForChild("DebugLog"))
local ProfileService = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("profileservice"))

local bootstrap = script.Parent.Parent
local Coin = require(bootstrap:WaitForChild("Economy"):WaitForChild("Coin"))

local ProfileStore = ProfileService.GetProfileStore("PlayerData", { Coins = 0 })
local Profiles: { [Player]: any } = {}

local function onPlayerAdded(player: Player)
	JumpCoinDebug.profileLoadStart(player)

	local key = "Player_" .. player.UserId
	local loadStart = os.clock()
	local profile = ProfileStore:LoadProfileAsync(key)
	local loadTime = os.clock() - loadStart

	if not profile then
		JumpCoinDebug.profileLoadDone(player, false)
		player:Kick("Failed to load data")
		return
	end

	JumpCoinDebug.profileLoadDone(player, true, loadTime)

	profile:ListenToRelease(function()
		Profiles[player] = nil
		Coin.onPlayerRemoving(player)
		if player:IsDescendantOf(Players) then
			player:Kick("Session ended")
		end
	end)

	if not player:IsDescendantOf(Players) then
		profile:Release()
		return
	end

	profile:Reconcile()
	Profiles[player] = profile
	Coin.onProfileLoaded(player, profile)
end

local function onPlayerRemoving(player: Player)
	Coin.onPlayerRemoving(player)
end

local function start()
	Coin.start(Profiles)

	for _, player in ipairs(Players:GetPlayers()) do
		task.defer(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

return {
	start = start,
	Profiles = Profiles,
}
