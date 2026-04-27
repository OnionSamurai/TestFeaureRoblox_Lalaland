--[[
	Temporary mocktest utility (dev Rojo tree only — see production.project.json):
	- Listens for BattleRadiusSpawnMocktest remote
	- Spawns a ring of CollectionService-tagged `battleradius` markers around requesting player
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local REMOTE_NAME = "BattleRadiusSpawnMocktest"
local BATTLERADIUS_TAG = "battleradius"
local DEFAULT_ZONE_ID = "zone_forest_1"
local MARKER_COUNT = 6
local RADIUS = 14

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
	local out: { BasePart } = {}
	local folder = ensureRootFolder()
	local center = hrp.Position

	for i = 1, MARKER_COUNT do
		local angle = ((i - 1) / MARKER_COUNT) * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * RADIUS, 0, math.sin(angle) * RADIUS)
		local pos = center + offset

		local p = Instance.new("Part")
		p.Name = ("MocktestBattleRadius_%d"):format(i)
		p.Anchored = true
		p.CanCollide = false
		p.Size = Vector3.new(2.5, 8, 2.5)
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(163, 106, 255)
		p.Shape = Enum.PartType.Cylinder
		p.Orientation = Vector3.new(0, 0, 90)
		p.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
		p:SetAttribute("ZoneId", DEFAULT_ZONE_ID)
		p:SetAttribute("MocktestBattleRadius", true)
		p:SetAttribute("MocktestOwnerUserId", player.UserId)
		p.Parent = folder

		CollectionService:AddTag(p, BATTLERADIUS_TAG)
		table.insert(out, p)
	end

	spawnedByPlayer[player] = out
end

local BattleRadiusSpawnMocktest = {}

function BattleRadiusSpawnMocktest.start()
	local janitor = Janitor.new()
	local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME) :: RemoteEvent

	janitor:Add(remote.OnServerEvent:Connect(function(player: Player)
		if not MocktestPolicy.enabled() then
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
