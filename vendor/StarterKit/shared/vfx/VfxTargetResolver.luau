--!strict
--[[
	Resolves **`VfxTargetRef`** → world **`CFrame`** for orchestrator spawn.
	Separate from **`VFXcontroller/TargetResolver`** (VFX asset `Target` / `TargetFollow` attrs on clones).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent:WaitForChild("VfxAnchorConfig"))
local TaggedAnchorLookup = require(script.Parent:WaitForChild("TaggedAnchorLookup"))
local VfxTargetRefModule = require(script.Parent:WaitForChild("VfxTargetRef"))

export type VfxTargetRef = VfxTargetRefModule.VfxTargetRef
export type PlayVfxPayload = VfxTargetRefModule.PlayVfxPayload

local VfxTargetResolver = {}

local function resolveCompanionCFrame(companionId: string): CFrame?
	local folder = Workspace:FindFirstChild(Config.CompanionFolderName)
	if not folder then
		return nil
	end
	for _, ch in folder:GetChildren() do
		if ch:IsA("BasePart") and CollectionService:HasTag(ch, Config.CompanionTag) then
			local idAttr = ch:GetAttribute(Config.CompanionIdAttr)
			local idStr = if typeof(idAttr) == "string"
				then idAttr
				elseif typeof(idAttr) == "number" then tostring(idAttr)
				else nil
			if idStr == companionId then
				return ch.CFrame
			end
		end
	end
	return nil
end

local function resolvePlayerCFrame(userIdStr: string?, useLocalPlayer: boolean): CFrame?
	if useLocalPlayer then
		local lp = Players.LocalPlayer
		local c = if lp then lp.Character else nil
		local hrp = if c then c:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			return hrp.CFrame
		end
		return nil
	end
	if typeof(userIdStr) ~= "string" or userIdStr == "" then
		return nil
	end
	local uid = tonumber(userIdStr)
	if not uid then
		return nil
	end
	local p = Players:GetPlayerByUserId(math.floor(uid))
	local c = if p then p.Character else nil
	local hrp = if c then c:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.CFrame
	end
	return nil
end

local function resolveFreeRayCFrame(ref: VfxTargetRef): CFrame?
	local origin = ref.freeOrigin
	local direction = ref.freeDirection
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or direction.Magnitude <= 1e-4 then
		return nil
	end
	local range = if typeof(ref.freeRange) == "number" and ref.freeRange > 0 then ref.freeRange else 40
	local ray = Workspace:Raycast(origin, direction.Unit * range)
	local point = if ray then ray.Position else (origin + direction.Unit * range)
	return CFrame.new(point)
end

function VfxTargetResolver.resolveSpawnCFrame(ref: VfxTargetRef): CFrame?
	if ref.spawnCFrame then
		return ref.spawnCFrame
	end

	if ref.anchorKind == "freeRay" then
		return resolveFreeRayCFrame(ref)
	end

	if ref.anchorKind == "entity" then
		local entityId = ref.anchorId
		if typeof(entityId) == "string" and entityId ~= "" then
			return TaggedAnchorLookup.resolveEntityCFrame(entityId, ref.scopeId)
		end
		return nil
	end

	if ref.anchorKind == "companion" then
		local companionId = ref.anchorId
		if typeof(companionId) == "string" and companionId ~= "" then
			return resolveCompanionCFrame(companionId)
		end
		return nil
	end

	if ref.anchorKind == "worldPoint" then
		if typeof(ref.worldCenter) == "Vector3" then
			return CFrame.new(ref.worldCenter)
		end
		return nil
	end

	if ref.anchorKind == "localPlayer" then
		return resolvePlayerCFrame(ref.anchorId, true)
	end

	if ref.anchorKind == "player" then
		return resolvePlayerCFrame(ref.anchorId, false)
	end

	return nil
end

function VfxTargetResolver.resolveFromPayload(payload: PlayVfxPayload): CFrame?
	local ref = VfxTargetRefModule.fromPlayVfxPayload(payload)
	if not ref then
		return nil
	end
	return VfxTargetResolver.resolveSpawnCFrame(ref)
end

return VfxTargetResolver
