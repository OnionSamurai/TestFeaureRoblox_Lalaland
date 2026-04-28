--!strict
--[[
	MOCKTEST (temporary): **H** toggles hover — one green `Highlight` on whatever you aim at that has
	`CollectionService` tag **`summon`** or **`ally`** (piercing ray through world).

	NOTE — Highlight vs Transparency:
	Roblox `Highlight` often mis-draws or looks wrong when the `Adornee` part has **Transparency > 0**
	(stacking with the outline). Keep hover targets **opaque** (e.g. smooth summon ghost uses `Transparency = 0`
	in `SummonVisualSmoother`) so the outline reads as a normal part highlight.

	Dev Rojo: `StarterPlayerScripts.Mocktest`.

	Disable: Workspace `Mocktest_SummonHighlightHover` = false (`MocktestPolicy`).
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local RAY_LENGTH = 256
local MAX_PIERCE_STEPS = 28
local PIERCE_SURFACE_EPS = 0.06
local SMOOTH_SUMMON_FOLDER = "_SummonVisualSmoothLocal"

local OUTLINE_HOVER = Color3.fromRGB(120, 255, 170)

local function summonEntityIdString(raw: any): string?
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	if typeof(raw) == "number" then
		return tostring(raw)
	end
	return nil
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

local function buildRaycastIgnore(): { Instance }
	local ignore: { Instance } = {}
	local char = Players.LocalPlayer.Character
	if char then
		table.insert(ignore, char)
	end
	--- Include `_SummonVisualSmoothLocal`: `ally` is on the smooth clone (`SummonVisualSmoother`), not RS templates.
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

local function findTaggedAncestor(part: BasePart, tag: string): Instance?
	local cur: Instance? = part
	while cur do
		if CollectionService:HasTag(cur, tag) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function summonSmoothGhostForHighlight(entityId: string): Instance?
	local smooth = Workspace:FindFirstChild(SMOOTH_SUMMON_FOLDER)
	if not smooth then
		return nil
	end
	local byName = smooth:FindFirstChild("SummonSmooth_" .. entityId)
	if byName then
		return byName
	end
	for _, ch in smooth:GetChildren() do
		local a = ch:GetAttribute("SummonEntityId")
		if typeof(a) == "string" and a == entityId then
			return ch
		end
		if typeof(a) == "number" and tostring(a) == entityId then
			return ch
		end
	end
	return nil
end

--- Walk from hit part up; first tagged `summon` gives `SummonEntityId` for ghost lookup.
local function summonEntityIdFromHit(hit: BasePart): string?
	local cur: Instance? = hit
	while cur do
		if CollectionService:HasTag(cur, "summon") then
			return summonEntityIdString(cur:GetAttribute("SummonEntityId"))
		end
		cur = cur.Parent
	end
	return nil
end

--- Pierce from camera; first geometry carrying **`summon`** (prefer smooth ghost) or **`ally`** wins.
local function pickHighlightAdorneeUnderMouse(screenPx: Vector2): Instance?
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil
	end
	local origin, direction = blendedPickRayOriginDir(cam, screenPx)
	local ignore = buildRaycastIgnore()
	local pos = origin
	local remaining = RAY_LENGTH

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

		if findTaggedAncestor(hit :: BasePart, "summon") then
			local eid = summonEntityIdFromHit(hit :: BasePart)
			if eid then
				local ghost = summonSmoothGhostForHighlight(eid)
				if ghost then
					return ghost
				end
			end
			return findTaggedAncestor(hit :: BasePart, "summon")
		end

		local allyInst = findTaggedAncestor(hit :: BasePart, "ally")
		if allyInst then
			return allyInst
		end

		appendIgnoreUnique(ignore, hit)
		local seg = (ray.Position - pos).Magnitude + PIERCE_SURFACE_EPS
		remaining -= seg
		pos = ray.Position + direction * PIERCE_SURFACE_EPS
	end

	return nil
end

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.SummonHighlightHover) then
	return
end

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui

local highlight = Instance.new("Highlight")
highlight.Name = "SummonHighlightHoverMocktest"
highlight.Enabled = false
highlight.Adornee = nil
highlight.FillTransparency = 1
highlight.OutlineColor = OUTLINE_HOVER
highlight.OutlineTransparency = 0.35
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.Parent = playerGui

local janitor = Janitor.new()
local hoverTestOn = false

janitor:Add(
	UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
		if input.KeyCode ~= Enum.KeyCode.H then
			return
		end
		hoverTestOn = not hoverTestOn
		print(("[SummonHighlightHoverMocktest] %s — H toggles; green Highlight on `summon` or `ally` under mouse"):format(if hoverTestOn then "ON" else "OFF"))
		if not hoverTestOn then
			highlight.Enabled = false
			highlight.Adornee = nil
		end
	end),
	"Disconnect"
)

janitor:Add(
	RunService.RenderStepped:Connect(function()
		if not hoverTestOn then
			return
		end
		local mouse = UserInputService:GetMouseLocation()
		local adornee = pickHighlightAdorneeUnderMouse(mouse)
		if adornee then
			highlight.OutlineColor = OUTLINE_HOVER
			if highlight.Adornee ~= adornee then
				highlight.Adornee = adornee
			end
			highlight.Enabled = true
		else
			highlight.Enabled = false
			highlight.Adornee = nil
		end
	end),
	"Disconnect"
)

janitor:Add(highlight, "Destroy")

print("[SummonHighlightHoverMocktest] loaded — H toggles; green Highlight on tagged summon or ally (see file NOTE on Transparency)")
