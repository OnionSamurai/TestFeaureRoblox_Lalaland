--!strict
--[[
	Per-client cosmetic smoothing for summon orbs in `Workspace.SummonWorldVisuals`.
	Server replicates sparse CFrame updates (low Hz); each client lerps a local ghost on
	RenderStepped. Purely visual — may differ slightly per client.

	Server parts stay authoritative for raycast targeting (`summon` tag). Ghosts are
	CanQuery=false and untagged so `ClientTargetSystem` still hits the replicated part.

	Smooth position must not use “distance to target” teleport: fast movement makes the ghost
	lag on purpose; that gap would false-trigger snaps. Only reset when the **replicated** orb
	jumps a large distance in one tick (respawn / stream pop-in).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local SummonFollowerConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig")
)

local SERVER_FOLDER_NAME = "SummonWorldVisuals"
local LOCAL_FOLDER_NAME = "_SummonVisualSmoothLocal"
--- If replicated orb jumps farther than this in one client tick, treat as teleport/respawn (not sprinting).
local TELEPORT_SNAP_STUDS = 128

local janitor: any = nil
local ghosts: { [string]: BasePart } = {}
local smoothPos: { [string]: Vector3 } = {}
local lastServerPos: { [string]: Vector3 } = {}

local function summonFolder(): Folder?
	local f = Workspace:FindFirstChild(SERVER_FOLDER_NAME)
	return if f and f:IsA("Folder") then f else nil
end

local function ensureLocalFolder(): Folder
	local existing = Workspace:FindFirstChild(LOCAL_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = LOCAL_FOLDER_NAME
	f.Parent = Workspace
	return f
end

local function summonEntityIdOf(part: BasePart): string?
	local v = part:GetAttribute("SummonEntityId")
	if typeof(v) == "string" and v ~= "" then
		return v
	end
	if typeof(v) == "number" then
		return tostring(v)
	end
	return nil
end

local function isTrackedServerOrb(p: Instance): boolean
	if not p:IsA("BasePart") then
		return false
	end
	local par = p.Parent
	if not par or par.Name ~= SERVER_FOLDER_NAME then
		return false
	end
	if not CollectionService:HasTag(p, "summon") then
		return false
	end
	return summonEntityIdOf(p) ~= nil
end

local function getOrCreateGhost(id: string): BasePart
	local g = ghosts[id]
	if g and g.Parent then
		return g
	end
	local part = Instance.new("Part")
	part.Name = "SummonSmooth_" .. id
	--- Lets UI (e.g. drag Highlight) find this clone if `Name` is truncated or mismatched vs lookup string.
	part:SetAttribute("SummonEntityId", id)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = true
	part.Parent = ensureLocalFolder()
	ghosts[id] = part
	return part
end

local function destroyGhost(id: string)
	local g = ghosts[id]
	if g then
		g:Destroy()
		ghosts[id] = nil
	end
	smoothPos[id] = nil
	lastServerPos[id] = nil
end

local function onRenderStepped(dt: number)
	local cfg = SummonFollowerConfig.get()
	local tau = math.max(1e-3, cfg.clientSummonVisualFollowTauSec)
	local alpha = 1 - math.exp(-dt / tau)

	local active: { [string]: boolean } = {}
	local folder = summonFolder()
	if not folder then
		local gone: { string } = {}
		for id in pairs(ghosts) do
			table.insert(gone, id)
		end
		for _, id in gone do
			destroyGhost(id)
		end
		return
	end

	for _, inst in folder:GetChildren() do
		if isTrackedServerOrb(inst) then
			local id = summonEntityIdOf(inst :: BasePart)
			if id then
				active[id] = true
				local serverPart = inst :: BasePart
				serverPart.LocalTransparencyModifier = 1

				local ghost = getOrCreateGhost(id)
				ghost:SetAttribute("SummonEntityId", id)
				ghost.Size = serverPart.Size
				ghost.Color = serverPart.Color
				ghost.Material = serverPart.Material
				ghost.Shape = serverPart.Shape
				--- Client-only ghost: keep **opaque** so `Highlight` / readability stay stable; server orb still carries real transparency (e.g. low HP fade).
				ghost.Transparency = 0
				ghost.CastShadow = serverPart.CastShadow

				local target = serverPart.Position
				local prevSample = lastServerPos[id]
				-- Do NOT snap on (smoothPos - target): while moving fast the ghost legitimately lags and would false-trigger.
				local serverJump = if prevSample then (target - prevSample).Magnitude else 0
				if serverJump > TELEPORT_SNAP_STUDS then
					smoothPos[id] = target
				else
					local prev = smoothPos[id]
					if not prev then
						smoothPos[id] = target
					else
						smoothPos[id] = prev:Lerp(target, alpha)
					end
				end
				lastServerPos[id] = target
				local pos = smoothPos[id] :: Vector3

				local scf = serverPart.CFrame
				ghost.CFrame = CFrame.fromMatrix(pos, scf.XVector, scf.YVector, scf.ZVector)
			end
		end
	end

	local rem: { string } = {}
	for id in pairs(ghosts) do
		if not active[id] then
			table.insert(rem, id)
		end
	end
	for _, id in rem do
		destroyGhost(id)
	end
end

local function resetServerOrbLocalTransparency()
	for _, inst in CollectionService:GetTagged("summon") do
		if inst:IsA("BasePart") then
			local par = inst.Parent
			if par and par.Name == SERVER_FOLDER_NAME then
				inst.LocalTransparencyModifier = 0
			end
		end
	end
end

local SummonVisualSmoother = {}

function SummonVisualSmoother.start()
	if janitor then
		return
	end
	local j = Janitor.new()
	janitor = j
	j:Add(RunService.RenderStepped:Connect(onRenderStepped), "Disconnect")
	j:Add(function()
		resetServerOrbLocalTransparency()
		local rem: { string } = {}
		for id in pairs(ghosts) do
			table.insert(rem, id)
		end
		for _, id in rem do
			destroyGhost(id)
		end
		local lf = Workspace:FindFirstChild(LOCAL_FOLDER_NAME)
		if lf and lf:IsA("Folder") then
			lf:Destroy()
		end
	end)
end

function SummonVisualSmoother.stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return SummonVisualSmoother
