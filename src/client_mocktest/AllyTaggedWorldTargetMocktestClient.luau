--!strict
--[[
	Dev-only: mouse pick on CollectionService-tagged "ally" world instances (non-player).
	Not synced in production.project.json.

	Returns the same shape as ClientTargetSystem.resolveAllyTargetUnderMouse for humanoid hits,
	but with allyUserId = local player (self-proxy) and isHumanoid = false for server + VFX.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientTargetSystem = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Targeting"):WaitForChild("ClientTargetSystem")
)
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

export type AllyMouseTarget = {
	isHumanoid: boolean,
	allyUserId: number?,
	adornee: Instance?,
	worldCenter: Vector3?,
}

local function centerForInstance(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Model") then
		local m = inst :: Model
		if m.PrimaryPart then
			return m.PrimaryPart.Position
		end
		local sum = Vector3.zero
		local count = 0
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				sum += d.Position
				count += 1
			end
		end
		if count > 0 then
			return sum / count
		end
	end
	return nil
end

local function findAllyTaggedAncestor(part: BasePart): Instance?
	local cur: Instance? = part
	while cur do
		if CollectionService:HasTag(cur, "ally") then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local M = {}

function M.resolveUnderMouse(screenPos: any, battle: { allyUserIdSet: { [number]: boolean } }, maxDistance: number): AllyMouseTarget?
	if not MocktestPolicy.enabled() then
		return nil
	end
	local part = ClientTargetSystem.raycastUnderMouse(screenPos, maxDistance, true)
	if not part then
		return nil
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model then
		local p = Players:GetPlayerFromCharacter(model)
		if p and battle.allyUserIdSet[p.UserId] == true then
			return nil
		end
	end
	local tagged = findAllyTaggedAncestor(part)
	if not tagged then
		return nil
	end
	local lp = Players.LocalPlayer
	if not lp then
		return nil
	end
	return {
		isHumanoid = false,
		allyUserId = lp.UserId,
		adornee = tagged,
		worldCenter = centerForInstance(tagged),
	}
end

return M
