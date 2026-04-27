--!strict
--[[
	Listens for BattlePlayVfx and forwards to shared VfxManager.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local vfxController = Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))
local TaggedVfxOrchestrator = require(vfxController:WaitForChild("TaggedVfxOrchestrator"))
local TaggedTrailSpiralOrchestrator = require(vfxController:WaitForChild("TaggedTrailSpiralOrchestrator"))
local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))

type SkillVfxPayload = {
	battleSessionId: string?,
	vfxSetId: string?,
	targetType: string?,
	sourcePath: string?,
	includeTrail: boolean?,
	trailSourcePath: string?,
	trailTagName: string?,
	resolvedTargetKind: string?,
	resolvedAllyUserId: number?,
	resolvedAllyWorldCenter: Vector3?,
	resolvedAllyIsHumanoid: boolean?,
	resolvedSummonEntityId: string?,
	resolvedEnemyTargetId: string?,
	resolvedFreeOrigin: Vector3?,
	resolvedFreeDirection: Vector3?,
	resolvedFreeRange: number?,
}

local janitor: any = nil
local registered = false

local function ensureVfxRegistrations()
	if registered then
		return
	end
	registered = true

	VfxManager.register("TaggedVfxOrchestrator", function(payload: any?)
		TaggedVfxOrchestrator.play(payload)
	end)

	VfxManager.register("TaggedTrailSpiralOrchestrator", function(payload: any?)
		TaggedTrailSpiralOrchestrator.play(payload)
	end)
end

local function resolveSpawnCFrame(payload: SkillVfxPayload): CFrame?
	if payload.resolvedTargetKind == "ally" or payload.resolvedTargetKind == "self" then
		-- Summon orb: prefer live tagged part (authoritative position) over a possibly stale worldCenter.
		if typeof(payload.resolvedSummonEntityId) == "string" and payload.resolvedSummonEntityId ~= "" then
			local folder = Workspace:FindFirstChild("SummonWorldVisuals")
			if folder then
				for _, ch in folder:GetChildren() do
					if ch:IsA("BasePart") and CollectionService:HasTag(ch, "summon") then
						local idAttr = ch:GetAttribute("SummonEntityId")
						local idStr = if typeof(idAttr) == "string" then idAttr elseif typeof(idAttr) == "number" then tostring(idAttr) else nil
						if idStr == payload.resolvedSummonEntityId then
							return ch.CFrame
						end
					end
				end
			end
		end
		-- World-anchored ally (non-humanoid): use server-provided center when present.
		if payload.resolvedAllyIsHumanoid == false and typeof(payload.resolvedAllyWorldCenter) == "Vector3" then
			return CFrame.new(payload.resolvedAllyWorldCenter)
		end
		local uid = payload.resolvedAllyUserId
		if typeof(uid) == "number" then
			local p = Players:GetPlayerByUserId(math.floor(uid))
			local c = if p then p.Character else nil
			local hrp = if c then c:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				return hrp.CFrame
			end
		end
	end
	if payload.resolvedTargetKind == "enemy" and typeof(payload.resolvedEnemyTargetId) == "string" then
		local host = MonsterEncounterHost.findHostByBattleTargetIdAny(payload.resolvedEnemyTargetId, payload.battleSessionId)
		local adornee = if host then MonsterEncounterHost.getMonsterHudAdornee(host) else nil
		if adornee then
			return adornee.CFrame
		end
	end
	if payload.resolvedTargetKind == "free" then
		local origin = payload.resolvedFreeOrigin
		local direction = payload.resolvedFreeDirection
		if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 1e-4 then
			local range = if typeof(payload.resolvedFreeRange) == "number" and payload.resolvedFreeRange > 0
				then payload.resolvedFreeRange
				else 40
			local ray = Workspace:Raycast(origin, direction.Unit * range)
			local point = if ray then ray.Position else (origin + direction.Unit * range)
			return CFrame.new(point)
		end
	end
	return nil
end

local function buildVfxPayload(payload: SkillVfxPayload): { [string]: any }
	local targetType = if typeof(payload.targetType) == "string" and payload.targetType ~= "" then payload.targetType else "self"
	local sourcePath = if typeof(payload.sourcePath) == "string" and payload.sourcePath ~= ""
		then payload.sourcePath
		else "Assets/VFXs/VFXset/Skills/Heal"

	local hasResolvedBattleTarget = payload.resolvedTargetKind ~= nil
	return {
		sourcePath = sourcePath,
		tagName = "VFXset",
		targetType = targetType,
		spawnCFrame = resolveSpawnCFrame(payload),
		preferResolvedTarget = hasResolvedBattleTarget,
		includeTrail = payload.includeTrail == true,
		trailSourcePath = payload.trailSourcePath,
		trailTagName = payload.trailTagName,
	}
end

local function start()
	if janitor then
		return
	end

	janitor = Janitor.new()
	ensureVfxRegistrations()
	local remote = ReplicatedStorage:WaitForChild("BattlePlayVfx") :: RemoteEvent
	janitor:Add(remote.OnClientEvent:Connect(function(rawPayload: any)
		if typeof(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: SkillVfxPayload
		local vfxSetId = if typeof(payload.vfxSetId) == "string" and payload.vfxSetId ~= ""
			then payload.vfxSetId
			else "TaggedVfxOrchestrator"
		VfxManager.play(vfxSetId, buildVfxPayload(payload))
	end), "Disconnect")
end

local function stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return {
	start = start,
	stop = stop,
}
