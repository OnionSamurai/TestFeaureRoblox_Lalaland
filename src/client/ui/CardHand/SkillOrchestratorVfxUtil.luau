--!strict
--[[
	Builds payloads for **`VfxManager` / TaggedVfxOrchestrator** from **`BattlePlayVfx`**-shaped skill tables.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))
local VfxStyle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("vfx"):WaitForChild("VfxStyle"))

export type SkillVfxPayload = {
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
	parentToSummonOrb: boolean?,
	vfxStyle: { [string]: any }?,
}

local SkillOrchestratorVfxUtil = {}

function SkillOrchestratorVfxUtil.resolveSpawnCFrame(payload: SkillVfxPayload): CFrame?
	if payload.resolvedTargetKind == "ally" or payload.resolvedTargetKind == "self" then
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

function SkillOrchestratorVfxUtil.buildOrchestratorPayload(payload: SkillVfxPayload): { [string]: any }
	local targetType = if typeof(payload.targetType) == "string" and payload.targetType ~= "" then payload.targetType else "self"
	local sourcePath = if typeof(payload.sourcePath) == "string" and payload.sourcePath ~= ""
		then payload.sourcePath
		else "Assets/VFXs/VFXset/Skills/Heal"

	-- Harness: preferResolvedTarget=false → TargetFollow tracks LocalPlayer HRP.
	-- Battle used true for any resolved target → cast snapshot, no follow.
	-- Self heal: match harness (follow LocalPlayer).
	-- Ally/enemy/free: keep snapshot — TargetResolver follow is LocalPlayer-only;
	--   witnesses must not attach FX to themselves (see VfxOrchestratorPayload).
	local kind = payload.resolvedTargetKind
	local preferResolvedTarget = kind ~= nil and kind ~= "self"
	return {
		sourcePath = sourcePath,
		tagName = "VFXset",
		targetType = targetType,
		spawnCFrame = SkillOrchestratorVfxUtil.resolveSpawnCFrame(payload),
		preferResolvedTarget = preferResolvedTarget,
		parentToSummonOrb = payload.parentToSummonOrb == true,
		resolvedSummonEntityId = payload.resolvedSummonEntityId,
		resolvedAllyUserId = payload.resolvedAllyUserId,
		includeTrail = payload.includeTrail == true,
		trailSourcePath = payload.trailSourcePath,
		trailTagName = payload.trailTagName,
		vfxStyle = VfxStyle.normalize(payload.vfxStyle),
	}
end

return SkillOrchestratorVfxUtil
