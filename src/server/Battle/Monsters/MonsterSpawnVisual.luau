--[[
	Builds totem-spawned monster world visuals: solid Part fallback, or BillboardGui + ImageLabel + JSON spec for client flipbook.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MonsterAnimationService = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("MonsterAnimationService"))
local MonsterSpriteComponent = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("MonsterSpriteComponent"))

local CatalogIndex = require(script.Parent.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))

local MonsterSpawnVisual = {}

local function spawnSolidPart(pos: Vector3, name: string): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(12, 18, 12)
	p.Anchored = true
	p.CanCollide = true
	p.Material = Enum.Material.Slate
	p.Color = Color3.fromRGB(140, 88, 88)
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	return p
end

--- Returns host BasePart and whether a sprite billboard was applied.
function MonsterSpawnVisual.createHost(pos: Vector3, name: string, monsterId: string): (BasePart, boolean)
	local def = CatalogIndex.MonsterDefs.get(monsterId)
	local sheet = if def then MonsterAnimationService.getSpriteSheet(def :: any) else nil
	local validSheet = MonsterSpriteComponent.validateSheet(sheet)
	local useSprite = validSheet ~= nil

	local part = spawnSolidPart(pos, name)
	if useSprite and validSheet then
		MonsterSpriteComponent.attachBillboard(part, validSheet)
		MonsterSpriteComponent.writeHostAttributes(part, validSheet, 8)
	else
		part:SetAttribute("MonsterSpriteBillboard", false)
	end

	return part, useSprite
end

return MonsterSpawnVisual

