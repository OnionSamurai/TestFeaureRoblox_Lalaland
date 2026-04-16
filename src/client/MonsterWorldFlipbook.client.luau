--[[
	Cycles ImageRect on totem-spawned monsters that carry SpriteSheetJson (see Server Battle MonsterSpawnVisual).
	Server sets the first frame; this client drives the flipbook so replication stays light.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MonsterSpriteComponent = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("MonsterSpriteComponent"))

local tracked: { [BasePart]: any } = {}

local function startForPart(part: BasePart)
	if tracked[part] then
		return
	end
	local cfg = MonsterSpriteComponent.decodeSheetFromHost(part)
	if not cfg then
		return
	end
	local img = MonsterSpriteComponent.resolveSpriteLabel(part)
	if not img then
		return
	end

	local frames = MonsterSpriteComponent.resolveFrames(part, cfg)
	if #frames == 0 then
		return
	end

	local janitor = Janitor.new()
	janitor:LinkToInstance(part)
	tracked[part] = janitor

	local state: MonsterSpriteComponent.SpriteFlipbookState = {
		frameIndex = 1,
		acc = 0,
	}

	janitor:Add(RunService.RenderStepped:Connect(function(dt)
		if not part.Parent then
			return
		end
		MonsterSpriteComponent.stepFlipbook(part, img, cfg, frames, state, dt)
	end), "Disconnect")

	janitor:Add(function()
		tracked[part] = nil
	end, true)
end

local function tryTrack(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	if not CollectionService:HasTag(inst, "monster") then
		return
	end
	startForPart(inst)
end

for _, inst in CollectionService:GetTagged("monster") do
	tryTrack(inst)
end

CollectionService:GetInstanceAddedSignal("monster"):Connect(function(inst)
	tryTrack(inst)
end)
