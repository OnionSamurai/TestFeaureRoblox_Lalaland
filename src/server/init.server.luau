-- Bootstrap server systems

--[[
	PlayerBase assignment: when a player joins, finds every PlayerBase in the game,
	checks through all available ones (Owner nil/empty), and assigns one to that
	player so every player gets exactly one base.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local OWNER_ATTRIBUTE = "Owner"
local playerIdStr = tostring

local function isBaseAvailable(base: Instance): boolean
	local owner = base:GetAttribute(OWNER_ATTRIBUTE)
	return owner == nil or (type(owner) == "string" and owner == "")
end

local function getAllPlayerBases(): { Instance }
	local all = {}
	for _, descendant in ipairs(game:GetDescendants()) do
		if descendant.Name == "PlayerBase" then
			table.insert(all, descendant)
		end
	end
	return all
end

local function getAvailablePlayerBases(): { Instance }
	local available = {}
	for _, base in ipairs(getAllPlayerBases()) do
		if isBaseAvailable(base) then
			table.insert(available, base)
		end
	end
	return available
end

local function playerAlreadyHasBase(player: Player): boolean
	local id = playerIdStr(player.UserId)
	for _, base in ipairs(getAllPlayerBases()) do
		if base:GetAttribute(OWNER_ATTRIBUTE) == id then
			return true
		end
	end
	return false
end

local function setPlayerBaseLabelToOwnerName(playerBase: Instance, player: Player): ()
	local billboardGui = playerBase:FindFirstChild("BillboardGui")
	if not billboardGui then
		return
	end
	local textLabel = billboardGui:FindFirstChild("TextLabel")
	if textLabel and textLabel:IsA("TextLabel") then
		textLabel.Text = player.DisplayName or player.Name
	end
end

local function assignPlayerBaseToPlayer(player: Player): ()
	if playerAlreadyHasBase(player) then
		return
	end
	local available = getAvailablePlayerBases()
	for _, base in ipairs(available) do
		if isBaseAvailable(base) then
			base:SetAttribute(OWNER_ATTRIBUTE, playerIdStr(player.UserId))
			setPlayerBaseLabelToOwnerName(base, player)
			return
		end
	end
end

do
	local janitor = Janitor.new()
	janitor:Add(Players.PlayerAdded:Connect(function(player)
		assignPlayerBaseToPlayer(player)
	end), "Disconnect")

	for _, player in ipairs(Players:GetPlayers()) do
		task.defer(function()
			assignPlayerBaseToPlayer(player)
		end)
	end
end
