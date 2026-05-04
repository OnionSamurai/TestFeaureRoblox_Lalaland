--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TargetPayloadSchema = require(script.Parent:WaitForChild("TargetPayloadSchema"))
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))

export type AllowedKinds = { [string]: boolean }

export type AllyMouseTarget = {
	isHumanoid: boolean,
	allyUserId: number?,
	adornee: Instance?,
	worldCenter: Vector3?,
}

export type FriendlySummonPick = {
	summonEntityId: string,
	ownerUserId: number,
	worldCenter: Vector3?,
	--- Tagged `summon` BasePart used for outline (optional).
	hitPart: BasePart?,
}

local ClientTargetSystem = {}
local Log = DebugLog.scope("ClientTargetSystem")

local SMOOTH_SUMMON_FOLDER = "_SummonVisualSmoothLocal"
local MAX_PIERCE_STEPS = 28
local PIERCE_SURFACE_EPS = 0.06

local function toScreenPos(inputOrPos: any): Vector2
	if typeof(inputOrPos) == "Vector2" then
		return inputOrPos
	end
	local ok, pos = pcall(function()
		return inputOrPos.Position
	end)
	if ok and typeof(pos) == "Vector3" then
		return Vector2.new(pos.X, pos.Y)
	end
	return Vector2.zero
end

local function blendedPickRayOriginDir(cam: Camera, screenPx: Vector2)
	local inset = GuiService:GetGuiInset()
	local vpPoint = screenPx - inset
	local screenRay = cam:ScreenPointToRay(screenPx.X, screenPx.Y)
	local viewportRay = cam:ViewportPointToRay(vpPoint.X, vpPoint.Y)
	local vh = cam.ViewportSize.Y
	local towardViewport = if vh > 1e-4 then math.clamp(vpPoint.Y / vh, 0, 1) else 0.5
	local origin = screenRay.Origin:Lerp(viewportRay.Origin, towardViewport)
	local direction = (screenRay.Direction:Lerp(viewportRay.Direction, towardViewport)).Unit
	return origin, direction
end

--- When `includeSmoothSummonVisuals` is true, `_SummonVisualSmoothLocal` is **not** excluded so rays can hit
--- the local `CanQuery` mesh tagged `ally` / `summon` (`SummonVisualSmoother`). Server summon drivers are not
--- ray-targetable; they only replicate position and attributes.
local function buildRaycastIgnore(excludeLocalCharacter: boolean?, includeSmoothSummonVisuals: boolean?): { Instance }
	local ignore: { Instance } = {}
	local localCharacter = Players.LocalPlayer.Character
	if excludeLocalCharacter ~= false and localCharacter then
		table.insert(ignore, localCharacter)
	end
	if includeSmoothSummonVisuals ~= true then
		local smoothLocal = Workspace:FindFirstChild(SMOOTH_SUMMON_FOLDER)
		if smoothLocal then
			table.insert(ignore, smoothLocal)
		end
	end
	return ignore
end

local function appendIgnoreUnique(ignore: { Instance }, inst: Instance)
	for _, x in ignore do
		if x == inst then
			return
		end
	end
	table.insert(ignore, inst)
end

local function summonEntityIdString(raw: any): string?
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	if typeof(raw) == "number" then
		return tostring(raw)
	end
	return nil
end

--- When `allyHealFallbackView` is set (ally / combined resolve only) and `summonHealIdSet` is **empty**,
--- allow any tagged summon owned by the local player or a player in `allyUserIdSet`.
--- If the visual summon id is stale but the owner is friendly, map back to that owner's healable battle summon id.
local function pickSummonFromPartTree(
	part: BasePart,
	summonHealIdSet: { [string]: boolean }?,
	allyHealFallbackView: {
		allyUserIdSet: { [number]: boolean },
		activeSummonEntityId: string?,
		summonByEntityId: { [string]: any }?,
	}?
): FriendlySummonPick?
	if not summonHealIdSet then
		return nil
	end
	local cur: Instance? = part
	while cur do
		if CollectionService:HasTag(cur, "summon") then
			local eid = summonEntityIdString(cur:GetAttribute("SummonEntityId"))
			local ownerAttr = cur:GetAttribute("SummonOwnerUserId")
			local ownerUid = if typeof(ownerAttr) == "number" then math.floor(ownerAttr) else 0
			local allowed = false
			local resolvedEntityId = eid
			if eid and summonHealIdSet[eid] == true then
				allowed = true
			elseif eid and allyHealFallbackView then
				local lp = Players.LocalPlayer
				if lp and (ownerUid == lp.UserId or allyHealFallbackView.allyUserIdSet[ownerUid] == true) then
					allowed = true
					if next(summonHealIdSet) ~= nil then
						local byId = allyHealFallbackView.summonByEntityId
						if byId then
							for healEid in summonHealIdSet do
								local row = byId[healEid]
								if row and row.ownerUserId == ownerUid then
									resolvedEntityId = healEid
									break
								end
							end
						end
						local active = allyHealFallbackView.activeSummonEntityId
						if
							resolvedEntityId == eid
							and active
							and ownerUid == lp.UserId
							and summonHealIdSet[active] == true
						then
							resolvedEntityId = active
						end
					end
				end
			end
			if allowed and resolvedEntityId then
				local ctr: Vector3? = nil
				local hitPart: BasePart? = nil
				if cur:IsA("BasePart") then
					local bp = cur :: BasePart
					ctr = bp.Position
					hitPart = bp
				elseif cur:IsA("Model") then
					local m = cur :: Model
					local pp = m.PrimaryPart
					if pp then
						ctr = pp.Position
						hitPart = pp
					else
						for _, d in m:GetDescendants() do
							if d:IsA("BasePart") then
								local bp = d :: BasePart
								hitPart = bp
								ctr = bp.Position
								break
							end
						end
					end
				end
				local pick = {}
				pick.summonEntityId = resolvedEntityId
				pick.ownerUserId = ownerUid
				pick.worldCenter = ctr
				pick.hitPart = hitPart
				return pick
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function pickAllyFromPartTree(
	part: BasePart,
	battleView: { allyUserIdSet: { [number]: boolean } }
): AllyMouseTarget?
	local model = part:FindFirstAncestorOfClass("Model")
	if model then
		local p = Players:GetPlayerFromCharacter(model)
		if p and battleView.allyUserIdSet[p.UserId] == true then
			return {
				isHumanoid = true,
				allyUserId = p.UserId,
				adornee = model,
				worldCenter = nil,
			}
		end
	end
	return nil
end

function ClientTargetSystem.parseAllowedSelectionKinds(targetMode: string?): AllowedKinds
	return TargetPayloadSchema.parseAllowedSelectionKinds(targetMode)
end

function ClientTargetSystem.raycastUnderMouse(
	screenPos: any,
	maxDistance: number,
	excludeLocalCharacter: boolean?,
	includeSmoothSummonVisuals: boolean?
): BasePart?
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil
	end
	local mouse = toScreenPos(screenPos)
	local origin, direction = blendedPickRayOriginDir(cam, mouse)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = buildRaycastIgnore(excludeLocalCharacter, includeSmoothSummonVisuals)
	local ray = Workspace:Raycast(origin, direction * maxDistance, params)
	local part = if ray then ray.Instance else nil
	if not part or not part:IsA("BasePart") then
		return nil
	end
	return part
end

--- Pierce world geometry (terrain, monsters, props) so a small summon orb behind the first hit can still be chosen.
function ClientTargetSystem.resolveAllyTargetUnderMouse(
	screenPos: any,
	battleView: { allyUserIdSet: { [number]: boolean } },
	maxDistance: number
): AllyMouseTarget?
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil
	end
	local mouse = toScreenPos(screenPos)
	local origin, direction = blendedPickRayOriginDir(cam, mouse)
	local ignore = buildRaycastIgnore(true)
	local pos = origin
	local remaining = maxDistance
	for _ = 1, MAX_PIERCE_STEPS do
		if remaining <= 1e-3 then
			break
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		local ray = Workspace:Raycast(pos, direction * remaining, params)
		if not ray then
			break
		end
		local hit = ray.Instance
		if not hit:IsA("BasePart") then
			break
		end
		local ally = pickAllyFromPartTree(hit :: BasePart, battleView)
		if ally then
			return ally
		end
		appendIgnoreUnique(ignore, hit)
		local seg = (ray.Position - pos).Magnitude + PIERCE_SURFACE_EPS
		remaining -= seg
		pos = ray.Position + direction * PIERCE_SURFACE_EPS
	end
	return nil
end

function ClientTargetSystem.resolveFriendlySummonUnderMouse(
	screenPos: any,
	summonHealIdSet: { [string]: boolean },
	maxDistance: number
): FriendlySummonPick?
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil
	end
	local mouse = toScreenPos(screenPos)
	local origin, direction = blendedPickRayOriginDir(cam, mouse)
	local ignore = buildRaycastIgnore(true)
	local pos = origin
	local remaining = maxDistance
	for _ = 1, MAX_PIERCE_STEPS do
		if remaining <= 1e-3 then
			break
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		local ray = Workspace:Raycast(pos, direction * remaining, params)
		if not ray then
			break
		end
		local hit = ray.Instance
		if not hit:IsA("BasePart") then
			break
		end
		local pick = pickSummonFromPartTree(hit :: BasePart, summonHealIdSet, nil)
		if pick then
			return pick
		end
		appendIgnoreUnique(ignore, hit)
		local seg = (ray.Position - pos).Magnitude + PIERCE_SURFACE_EPS
		remaining -= seg
		pos = ray.Position + direction * PIERCE_SURFACE_EPS
	end
	return nil
end

--- For ally-target cards: walk the same pierced ray; **summon** wins over **ally humanoid** when both appear on the chain (typical when orb sits in front of a body).
--- Pass `includeSmoothSummonVisuals = true` so rays can hit the local smooth mesh (`SummonVisualSmoother` tags `summon` + `SummonEntityId`) for card-drag highlight / play.
function ClientTargetSystem.resolveAllyOrFriendlySummonUnderMouse(
	screenPos: any,
	battleView: { allyUserIdSet: { [number]: boolean } },
	summonHealIdSet: { [string]: boolean },
	maxDistance: number,
	includeSmoothSummonVisuals: boolean?
): (AllyMouseTarget?, FriendlySummonPick?)
	local cam = Workspace.CurrentCamera
	if not cam then
		Log:trace("targetResolveRejected", "Skipped ally/summon resolve because camera is unavailable")
		return nil, nil
	end
	local mouse = toScreenPos(screenPos)
	local origin, direction = blendedPickRayOriginDir(cam, mouse)
	local ignore = buildRaycastIgnore(true, includeSmoothSummonVisuals)
	local pos = origin
	local remaining = maxDistance
	for _ = 1, MAX_PIERCE_STEPS do
		if remaining <= 1e-3 then
			break
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		local ray = Workspace:Raycast(pos, direction * remaining, params)
		if not ray then
			break
		end
		local hit = ray.Instance
		if not hit:IsA("BasePart") then
			break
		end
		local bp = hit :: BasePart
		local summonPick = pickSummonFromPartTree(bp, summonHealIdSet, battleView)
		if summonPick then
			Log:trace("targetResolveSuccess", "Resolved friendly summon target", {
				selectionKind = "ally",
				result = "summon",
				summonEntityId = summonPick.summonEntityId,
				ownerUserId = summonPick.ownerUserId,
			})
			return nil, summonPick
		end
		local allyPick = pickAllyFromPartTree(bp, battleView)
		if allyPick then
			Log:trace("targetResolveSuccess", "Resolved ally humanoid target", {
				selectionKind = "ally",
				result = "humanoid",
				allyUserId = allyPick.allyUserId,
			})
			return allyPick, nil
		end
		appendIgnoreUnique(ignore, hit)
		local seg = (ray.Position - pos).Magnitude + PIERCE_SURFACE_EPS
		remaining -= seg
		pos = ray.Position + direction * PIERCE_SURFACE_EPS
	end
	Log:trace("targetResolveRejected", "No ally or friendly summon target was resolved", {
		selectionKind = "ally",
	})
	return nil, nil
end

function ClientTargetSystem.isSelfHovered(screenPos: any, maxDistance: number): boolean
	local localCharacter = Players.LocalPlayer.Character
	if not localCharacter then
		return false
	end
	local hitPart = ClientTargetSystem.raycastUnderMouse(screenPos, maxDistance, false)
	return hitPart ~= nil and hitPart:IsDescendantOf(localCharacter)
end

return ClientTargetSystem