--[[
	ProfileService bootstrap: loads player profiles.
	Delegates data logic to modules (Coin, Inventory, Stats, etc.).
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local ProfileService = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("profileservice"))

local bootstrap = script.Parent.Parent
local Coin = require(bootstrap:WaitForChild("Economy"):WaitForChild("Coin"))
local Inventory = require(bootstrap:WaitForChild("Inventory"):WaitForChild("Inventory"))
local SummonRosterSync = require(bootstrap:WaitForChild("Summon"):WaitForChild("SummonRosterSync"))
local ProfileConfig = require(bootstrap.Parent:WaitForChild("config"):WaitForChild("ProfileConfig"))
local MockProfile = require(bootstrap.Parent:WaitForChild("config"):WaitForChild("MockProfile"))

local function ensureLeaderstats(player: Player, profile: any)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end

	local gold = ls:FindFirstChild("Gold")
	if not gold then
		gold = Instance.new("IntValue")
		gold.Name = "Gold"
		gold.Parent = ls
	end

	local exp = ls:FindFirstChild("Exp")
	if not exp then
		exp = Instance.new("IntValue")
		exp.Name = "Exp"
		exp.Parent = ls
	end

	gold.Value = tonumber(profile.Data.Coins) or 0
	exp.Value = tonumber(profile.Data.Experience) or 0
end

local ProfileStore = ProfileService.GetProfileStore(ProfileConfig.StoreName, {
	Coins = 0,
	Experience = 0,
	--- Stack counts for item ids granted by drops (e.g. monster loot).
	ItemStash = {},
	--- Battle loadout (IDs only); PlayerProfileSheet.DEFAULT fills tuning when keys missing(backfilled).
	Battle = {
		equippedEquipmentIds = { "equip_xp_mentor_sigil" },
		activeSummonId = "summon_starter_fox",
		ownedSummonIds = { "summon_starter_fox", "summon_ice_sprite", "summon_stone_wisp" },
		summonLoadoutIds = { "summon_starter_fox", "summon_ice_sprite", "summon_stone_wisp" },
		ownedCardIds = {
			"mock_strike",
			"mock_guard",
			"mock_focus",
			"mock_spark",
			"mock_bloom",
			"mock_tap",
		},
		characterPoolCardIds = {},
		encounterMonsterId = "monster_forest_wolf",
		devBypassOwnership = true,
		playerBattleHpMax = 100,
		playerBattleHpCurrent = 100,
		rewardModifierInstances = {},
	},
})
if RunService:IsStudio() and MockProfile.Config.UseMockDataService then
	--- In-memory `ProfileStore.Mock`; scenario patch from **`MockProfile/Scenarios/`** after Reconcile.
	ProfileStore = ProfileStore.Mock
end
local Profiles: { [Player]: any } = {}
local loadingByUserId: { [number]: boolean } = {}
local loadAttemptsByUserId: { [number]: number } = {}
local started = false

local function onPlayerAdded(player: Player)
	-- Quick-fix guard: prevent accidental multiple parallel loads for same player.
	if loadingByUserId[player.UserId] then
		return
	end
	loadingByUserId[player.UserId] = true
	loadAttemptsByUserId[player.UserId] = (loadAttemptsByUserId[player.UserId] or 0) + 1
	if ProfileConfig.DebugLogLoads and loadAttemptsByUserId[player.UserId] > 1 then
		warn(
			("[ProfileService] LoadProfileAsync attempted more than once for userId=%d attempts=%d"):format(
				player.UserId,
				loadAttemptsByUserId[player.UserId]
			)
		)
	end

	local key = "Player_" .. player.UserId
	local profile = ProfileStore:LoadProfileAsync(key)

	if not profile then
		loadingByUserId[player.UserId] = nil
		player:Kick("Failed to load data")
		return
	end

	profile:ListenToRelease(function()
		loadingByUserId[player.UserId] = nil
		Profiles[player] = nil
		Coin.onPlayerRemoving(player)
		if player:IsDescendantOf(Players) then
			player:Kick("Session ended")
		end
	end)

	if not player:IsDescendantOf(Players) then
		profile:Release()
		loadingByUserId[player.UserId] = nil
		return
	end

	profile:Reconcile()
	if RunService:IsStudio() and MockProfile.Config.UseMockDataService then
		MockProfile.applyAfterReconcile(profile)
	end
	Profiles[player] = profile
	loadingByUserId[player.UserId] = nil
	Coin.onProfileLoaded(player, profile)
	ensureLeaderstats(player, profile)
	Inventory.onProfileLoaded(player, profile)
	SummonRosterSync.onProfileLoaded(player, profile)
end

local function onPlayerRemoving(player: Player)
	Coin.onPlayerRemoving(player)
end

local function start()
	if started then
		return
	end
	started = true

	Coin.start(Profiles)
	Inventory.start(Profiles)
	SummonRosterSync.start(Profiles)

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
