--!strict
--[[
	Production ally targeting: ray hits **local player's active summon** smooth visual tagged `ally`
	(`SummonVisualSmoother` applies tag + `SummonEntityId` on the display).

	Falls through after `ClientTargetSystem.resolveAllyOrFriendlySummonUnderMouse` when you need
	world-anchored summon mesh picks (same contract as the former mocktest client).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientTargetSystem = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Targeting"):WaitForChild("ClientTargetSystem")
)

export type AllyTaggedSummonMouseTarget = {
	isHumanoid: boolean,
	allyUserId: number?,
	adornee: Instance?,
	worldCenter: Vector3?,
	--- When present, server `TargetResolver` resolves heal to summon HP (required for correct heal).
	summonEntityId: string?,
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

local function summonEntityIdFromInstance(inst: Instance): string?
	local cur: Instance? = inst
	while cur do
		local v = cur:GetAttribute("SummonEntityId")
		if typeof(v) == "string" and v ~= "" then
			return v
		end
		cur = cur.Parent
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

function M.tryResolveAllyTaggedSummonUnderMouse(
	screenPos: any,
	battle: { allyUserIdSet: { [number]: boolean } },
	maxDistance: number
): AllyTaggedSummonMouseTarget?
	local part = ClientTargetSystem.raycastUnderMouse(screenPos, maxDistance, true, true)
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
	local sumId = summonEntityIdFromInstance(tagged)
	return {
		isHumanoid = false,
		allyUserId = lp.UserId,
		adornee = tagged,
		worldCenter = centerForInstance(tagged),
		summonEntityId = sumId,
	}
end

return M
