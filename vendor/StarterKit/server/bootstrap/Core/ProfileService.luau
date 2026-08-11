--[[
	Minimal ProfileService bootstrap — extend `ProfileTemplate` for your game.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local ProfileService = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("profileservice"))
local ProfileConfig = require(script.Parent.Parent.Parent:WaitForChild("config"):WaitForChild("ProfileConfig"))

local ProfileTemplate = {
	Coins = 0,
	Experience = 0,
}

local ProfileStore = ProfileService.GetProfileStore(ProfileConfig.StoreName, ProfileTemplate)
if RunService:IsStudio() and ProfileConfig.UseMockDataService then
	ProfileStore = ProfileStore.Mock
end

local Profiles: { [Player]: any } = {}
local started = false

local function onPlayerAdded(player: Player)
	local key = "Player_" .. player.UserId
	local profile = ProfileStore:LoadProfileAsync(key)
	if not profile then
		player:Kick("Failed to load data")
		return
	end

	profile:ListenToRelease(function()
		Profiles[player] = nil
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
end

local function start()
	if started then
		return
	end
	started = true

	for _, player in ipairs(Players:GetPlayers()) do
		task.defer(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
end

return {
	start = start,
	Profiles = Profiles,
}
