--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local TargetPayloadSchema = require(script.Parent:WaitForChild("TargetPayloadSchema"))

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

local function blendedPickRayOriginDir(cam: Camera, screenPx: Vector2): (Vector3, Vector3)
	local inset = GuiService:GetGuiInset()
	local vpPoint = screenPx - inset
	local rayScreen = cam:ScreenPointToRay(screenPx.X, screenPx.Y)
	local rayViewport = cam:ViewportPointToRay(vpPoint.X, vpPoint.Y)
	local vh = cam.ViewportSize.Y
	local towardViewport = if vh > 1e-4 then math.clamp(vpPoint.Y / vh, 0, 1) else 0.5
	local origin = rayScreen.Origin:Lerp(rayViewport.Origin, towardViewport)
	local direction = (rayScreen.Direction:Lerp(rayViewport.Direction, towardViewport)).Unit
	return origin, direction
end

--- When `includeSmoothSummonVisuals` is true, `_SummonVisualSmoothLocal` is **not** excluded so rays can hit
--- local `CanQuery` mesh tagged `ally` (`SummonVisualSmoother`). Default false keeps prior behavior for pierce-to-orb targeting.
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

local function pickSummonFromPartTree(
	part: BasePart,
	summonHealIdSet: { [string]: boolean }?
): FriendlySummonPick?
	if not summonHealIdSet then
		return nil
	end
	local cur: Instance? = part
	while cur do
		if CollectionService:HasTag(cur, "summon") then
			local eid = summonEntityIdString(cur:GetAttribute("SummonEntityId"))
			if eid and summonHealIdSet[eid] == true then
				local ownerAttr = cur:GetAttribute("SummonOwnerUserId")
				local ownerUid = if typeof(ownerAttr) == "number" then math.floor(ownerAttr) else 0
				local ctr: Vector3? = nil
				local hitPart: BasePart? = nil
				if cur:IsA("BasePart") then
					local bp = cur :: BasePart
					ctr = bp.Position
					hitPart = bp
				end
				return {
					summonEntityId = eid,
					ownerUserId = ownerUid,
					worldCenter = ctr,
					hitPart = hitPart,
				}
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
		local pick = pickSummonFromPartTree(hit :: BasePart, summonHealIdSet)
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
function ClientTargetSystem.resolveAllyOrFriendlySummonUnderMouse(
	screenPos: any,
	battleView: { allyUserIdSet: { [number]: boolean } },
	summonHealIdSet: { [string]: boolean },
	maxDistance: number
): (AllyMouseTarget?, FriendlySummonPick?)
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil, nil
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
		local bp = hit :: BasePart
		local summonPick = pickSummonFromPartTree(bp, summonHealIdSet)
		if summonPick then
			return nil, summonPick
		end
		local allyPick = pickAllyFromPartTree(bp, battleView)
		if allyPick then
			return allyPick, nil
		end
		appendIgnoreUnique(ignore, hit)
		local seg = (ray.Position - pos).Magnitude + PIERCE_SURFACE_EPS
		remaining -= seg
		pos = ray.Position + direction * PIERCE_SURFACE_EPS
	end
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
