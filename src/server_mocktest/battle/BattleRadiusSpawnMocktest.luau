--[[
	Temporary mocktest wiring (dev Rojo tree only — see production.project.json):
	- Listens for BattleRadiusSpawnMocktest remote
	- Delegates marker geometry to `Shared.Mocktest.MocktestBattleRadiusMarkers`
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local MocktestBattleRadiusMarkers = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mocktest"):WaitForChild("battle"):WaitForChild("MocktestBattleRadiusMarkers")
)

local REMOTE_NAME = "BattleRadiusSpawnMocktest"

local rootFolder: Folder? = nil
local spawnedByPlayer: { [Player]: { BasePart } } = {}
local keepJanitor: any = nil

local function ensureRootFolder(): Folder
	if rootFolder and rootFolder.Parent then
		return rootFolder
	end
	local folder = Workspace:FindFirstChild("MocktestBattleRadiusMarkers")
	if folder and folder:IsA("Folder") then
		rootFolder = folder
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = "MocktestBattleRadiusMarkers"
	created.Parent = Workspace
	rootFolder = created
	return created
end

local function clearPlayerMarkers(player: Player)
	local list = spawnedByPlayer[player]
	if not list then
		return
	end
	spawnedByPlayer[player] = nil
	for _, inst in list do
		if inst and inst.Parent then
			inst:Destroy()
		end
	end
end

local function getPlayerRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function spawnForPlayer(player: Player)
	local hrp = getPlayerRoot(player)
	if not hrp then
		return
	end

	clearPlayerMarkers(player)
	local folder = ensureRootFolder()
	local center = hrp.Position
	local parts = MocktestBattleRadiusMarkers.createRingMarkers(folder, center, player.UserId, nil)
	spawnedByPlayer[player] = parts
end

local BattleRadiusSpawnMocktest = {}

function BattleRadiusSpawnMocktest.spawnForPlayer(player: Player)
	spawnForPlayer(player)
end

function BattleRadiusSpawnMocktest.start()
	local janitor = Janitor.new()
	local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME) :: RemoteEvent

	janitor:Add(remote.OnServerEvent:Connect(function(player: Player)
		if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.BattleRadiusSpawn) then
			return
		end
		spawnForPlayer(player)
	end), "Disconnect")

	janitor:Add(Players.PlayerRemoving:Connect(function(player: Player)
		clearPlayerMarkers(player)
	end), "Disconnect")

	keepJanitor = janitor
end

return BattleRadiusSpawnMocktest
