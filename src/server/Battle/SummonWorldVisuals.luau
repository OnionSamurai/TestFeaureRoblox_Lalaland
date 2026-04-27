--!strict
--[[
	Server-owned summon orbs in Workspace — replicate to all clients for shared visibility.
	Ambient companion when player is not in battle; battle uses live `session.summons` rows.

	Visual cadence is intentionally low (`worldVisualTargetFps`); each client smooths motion locally
	(`SummonVisualSmoother`) while this module snaps CFrame on each tick. Server part stays the
	raycast target for summon heals.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local SummonFollowerConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig")
)
local SummonFollowerLayout = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Summon"):WaitForChild("SummonFollowerLayout")
)

export type Provider = {
	eachBattleSession: (cb: (sessionId: string, session: any) -> ()) -> (),
	isPlayerInBattle: (player: Player) -> boolean,
}

local FOLDER_NAME = "SummonWorldVisuals"

local provider: Provider? = nil
local janitor: any = nil
local visualAccumSec = 0.0
local folder: Folder? = nil
local parts: { [string]: BasePart } = {}

local function ensureFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = FOLDER_NAME
	f.Parent = Workspace
	folder = f
	return f
end

local function destroyPart(id: string)
	local p = parts[id]
	if p then
		p:Destroy()
		parts[id] = nil
	end
end

local function ensurePart(
	id: string,
	ownerUserId: number,
	hpCurrent: number,
	hpMax: number
): BasePart
	local p = parts[id]
	if not p or not p.Parent then
		p = Instance.new("Part")
		p.Name = "Summon_" .. id
		p.Size = Vector3.new(2.2, 2.6, 2.2)
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(220, 160, 90)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = true
		p.CastShadow = true
		p:SetAttribute("SummonEntityId", id)
		p:SetAttribute("SummonOwnerUserId", ownerUserId)
		CollectionService:AddTag(p, "summon")
		p.Parent = ensureFolder()
		parts[id] = p
	end
	p:SetAttribute("SummonOwnerUserId", ownerUserId)
	p:SetAttribute("SummonHpCurrent", hpCurrent)
	p:SetAttribute("SummonHpMax", hpMax)
	local dead = hpCurrent <= 0
	p.Transparency = if dead then 0.85 else 0.1
	return p
end

local function collectDesired(): { [string]: boolean }
	local want: { [string]: boolean } = {}
	local prov = provider
	if not prov then
		return want
	end
	prov.eachBattleSession(function(_sid: string, session: any)
		local sums = session.summons
		if type(sums) == "table" then
			for _, s in sums :: { any } do
				if type(s) == "table" and type(s.summonEntityId) == "string" and s.summonEntityId ~= "" then
					want[s.summonEntityId] = true
				end
			end
		end
	end)
	for _, plr in Players:GetPlayers() do
		if not prov.isPlayerInBattle(plr) then
			want[("ambient_%d"):format(plr.UserId)] = true
		end
	end
	return want
end

local function tickVisuals(_dt: number)
	local prov = provider
	if not prov then
		return
	end
	local clock = os.clock()
	local want = collectDesired()

	local toRemove: { string } = {}
	for id in pairs(parts) do
		if not want[id] then
			table.insert(toRemove, id)
		end
	end
	for _, id in toRemove do
		destroyPart(id)
	end

	prov.eachBattleSession(function(_sid: string, session: any)
		local sums = session.summons
		if type(sums) ~= "table" then
			return
		end
		for _, s in sums :: { any } do
			if type(s) ~= "table" or type(s.summonEntityId) ~= "string" or s.summonEntityId == "" then
				continue
			end
			local ownerUid = if type(s.ownerUserId) == "number" then math.floor(s.ownerUserId) else 0
			local hpC = if type(s.hpCurrent) == "number" then s.hpCurrent else 1
			local hpM = if type(s.hpMax) == "number" then s.hpMax else 1
			local part = ensurePart(s.summonEntityId, ownerUid, hpC, hpM)
			local ownerPlr = Players:GetPlayerByUserId(ownerUid)
			local char = if ownerPlr then ownerPlr.Character else nil
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				local ideal = SummonFollowerLayout.computeIdealCFrame(hrp :: BasePart, s.summonEntityId, clock, "battle")
				part.CFrame = ideal
			end
		end
	end)

	for _, plr in Players:GetPlayers() do
		if prov.isPlayerInBattle(plr) then
			continue
		end
		local id = ("ambient_%d"):format(plr.UserId)
		if not want[id] then
			continue
		end
		local part = ensurePart(id, plr.UserId, 1, 1)
		local char = plr.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local ideal = SummonFollowerLayout.computeIdealCFrame(hrp :: BasePart, id, clock, "ambient")
			part.CFrame = ideal
		end
	end
end

local function onHeartbeat(dt: number)
	local cfg = SummonFollowerConfig.get()
	local stepSec = 1 / math.clamp(cfg.worldVisualTargetFps, 1, 60)
	visualAccumSec += dt
	--- One visual tick max per Heartbeat avoids bursty replication (which reads as micro-stutter).
	if visualAccumSec < stepSec then
		return
	end
	visualAccumSec -= stepSec
	tickVisuals(stepSec)
end

local SummonWorldVisuals = {}

function SummonWorldVisuals.configure(p: Provider)
	provider = p
end

function SummonWorldVisuals.start()
	if janitor then
		return
	end
	janitor = Janitor.new()
	janitor:Add(RunService.Heartbeat:Connect(onHeartbeat), "Disconnect")
	janitor:Add(
		Players.PlayerRemoving:Connect(function(plr: Player)
			destroyPart(("ambient_%d"):format(plr.UserId))
		end),
		"Disconnect"
	)
	janitor:Add(function()
		for id in pairs(parts) do
			destroyPart(id)
		end
		if folder and folder.Parent then
			folder:Destroy()
		end
		folder = nil
		provider = nil
		visualAccumSec = 0.0
	end)
end

function SummonWorldVisuals.stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return SummonWorldVisuals
