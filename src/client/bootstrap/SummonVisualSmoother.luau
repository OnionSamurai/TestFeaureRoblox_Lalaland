--!strict
--[[
	Per-client cosmetic smoothing for summon **anchors** in `Workspace.SummonWorldVisuals`.

	**Replace mechanic (same for overworld and battle — no separate battle branch):**
	- One **stable** replicated server part per player (`Name` = `Summon_wmcompanion_<userId>`); battle vs
	  OOB only changes **attributes** on that same part (`SummonVisualAsset`, `SummonEntityId`, HP…).
	- Locally: an invisible **VizAnchor** part holds smoothed CFrame; the **visible** RS clone (or sphere)
	  is **parented under** that anchor. On switch we **destroy only the child display** and re-clone under
	  the **same** anchor so motion/smoothing maps do not reset — not a second spawn pipeline for combat.

	Server replicates sparse CFrame updates (low Hz); each client lerps toward the anchor and draws from
	`SummonVisualAsset` → `ReplicatedStorage.Assets.Summons.Base` or sphere fallback.

	Server anchors stay authoritative for raycast (`summon` tag). Smooth clones default `CanQuery=false`;
	the **local player's** active summon mesh uses **`CanQuery=true`** so ally/heal rays can hit the **`ally`**-tagged display (`AllyTaggedSummonPickClient`).
	server parts get `LocalTransparencyModifier = 1` while tracked.

	**Client tracking:** `CollectionService` tags can replicate after the part; we also accept
	`SummonOwnerUserId` + `SummonEntityId` so the **same** replace path runs even before the tag arrives.
	Sphere fallbacks upgrade to RS models once templates exist.

	**Debug:** `Workspace:SetAttribute("DebugSummonWorldVisual", true)` — logs when display **cache key** changes.

	**Verbose:** `Workspace:SetAttribute("DebugSummonWorldVisualVerbose", true)` — every ~0.25s per tracked orb
	(attrs, tag, template, display class) + **every ~1s** a dump of all `SummonWorldVisuals` folder BaseParts (TRACKED vs SKIP reason).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local SummonFollowerConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig")
)

local SERVER_FOLDER_NAME = "SummonWorldVisuals"
local LOCAL_FOLDER_NAME = "_SummonVisualSmoothLocal"
local TELEPORT_SNAP_STUDS = 128

local janitor: any = nil
--- Cosmetic mesh (Model or Part) parented under `vizAnchors[trackKey]` when possible.
local displays: { [string]: Instance } = {}
--- Invisible local anchor; CFrame = smoothed target; children are reparented / swapped on asset change.
local vizAnchors: { [string]: BasePart } = {}
local smoothPos: { [string]: Vector3 } = {}
local smoothCFrame: { [string]: CFrame } = {}
local lastServerPos: { [string]: Vector3 } = {}
local lastAssetKey: { [string]: string } = {}
local lastVerboseFolderDumpAt: number = 0
local lastVerbosePerTrackAt: { [string]: number } = {}

local function isSummonVisualDebugEnabled(): boolean
	local v = Workspace:GetAttribute("DebugSummonWorldVisual")
	return v == true or v == 1
end

local function isSummonVisualDebugVerbose(): boolean
	local v = Workspace:GetAttribute("DebugSummonWorldVisualVerbose")
	return v == true or v == 1
end

local function summonFolder(): Folder?
	local f = Workspace:FindFirstChild(SERVER_FOLDER_NAME)
	return if f and f:IsA("Folder") then f else nil
end

local function ensureLocalFolder(): Folder
	local existing = Workspace:FindFirstChild(LOCAL_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = LOCAL_FOLDER_NAME
	f.Parent = Workspace
	return f
end

--- Stable client/smooth map key: replicated server part `Name` (e.g. `Summon_wmcompanion_123`).
local function displayTrackKey(serverPart: BasePart): string
	return serverPart.Name
end

local function summonEntityIdOf(part: BasePart): string?
	local v = part:GetAttribute("SummonEntityId")
	if typeof(v) == "string" and v ~= "" then
		return v
	end
	if typeof(v) == "number" then
		return tostring(v)
	end
	return nil
end

local function visualAssetKey(serverPart: BasePart): string
	local v = serverPart:GetAttribute("SummonVisualAsset")
	if typeof(v) == "string" and v ~= "" then
		return v
	end
	return "SummonA"
end

local function isTrackedServerOrb(p: Instance): boolean
	if not p:IsA("BasePart") then
		return false
	end
	local par = p.Parent
	if not par or par.Name ~= SERVER_FOLDER_NAME then
		return false
	end
	if summonEntityIdOf(p) == nil then
		return false
	end
	if CollectionService:HasTag(p, "summon") then
		return true
	end
	--- Tag replication can lag behind the instance; companion orbs always set `SummonOwnerUserId` on the server.
	return typeof(p:GetAttribute("SummonOwnerUserId")) == "number"
end

--- Why a `SummonWorldVisuals` BasePart is not smoothed (for folder dumps).
local function whyOrbSkipped(serverPart: BasePart): string
	local par = serverPart.Parent
	if not par or par.Name ~= SERVER_FOLDER_NAME then
		return "wrong_parent"
	end
	if summonEntityIdOf(serverPart) == nil then
		return "missing_or_empty_SummonEntityId"
	end
	if CollectionService:HasTag(serverPart, "summon") then
		return "BUG_should_be_tracked"
	end
	if typeof(serverPart:GetAttribute("SummonOwnerUserId")) ~= "number" then
		return "no_summon_tag_and_no_SummonOwnerUserId"
	end
	return "unknown"
end

local function findTemplateModel(assetName: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end
	local summ = assets:FindFirstChild("Summons")
	if not summ then
		return nil
	end
	local base = summ:FindFirstChild("Base")
	if not base then
		return nil
	end
	local t = base:FindFirstChild(assetName)
	if t and t:IsA("Model") then
		return t
	end
	return nil
end

local function isLocalSummonOwner(serverPart: BasePart): boolean
	local lp = Players.LocalPlayer
	if not lp then
		return false
	end
	local uid = serverPart:GetAttribute("SummonOwnerUserId")
	return typeof(uid) == "number" and uid == lp.UserId
end

local function prepareClonedModel(clone: Model, serverPart: BasePart)
	local queryable = isLocalSummonOwner(serverPart)
	if not clone.PrimaryPart then
		local named = clone:FindFirstChild("Part")
		if named and named:IsA("BasePart") then
			clone.PrimaryPart = named
		else
			local any = clone:FindFirstChildWhichIsA("BasePart", true)
			if any then
				clone.PrimaryPart = any
			end
		end
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = queryable
		end
	end
end

local function applyHpFadeOnModel(root: Model, serverPart: BasePart)
	local hpC = serverPart:GetAttribute("SummonHpCurrent")
	local dead = typeof(hpC) == "number" and hpC <= 0
	local targetT = if dead then 0.85 else 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 0
			d.Transparency = targetT
		end
	end
end

local function destroyDisplayVisualOnly(trackKey: string)
	local inst = displays[trackKey]
	if inst then
		if CollectionService:HasTag(inst, "ally") then
			CollectionService:RemoveTag(inst, "ally")
		end
		inst:Destroy()
		displays[trackKey] = nil
	end
end

--- `ally` tag on smooth clone so `AllyTaggedSummonPickClient` can ray-hit summons for heals (local owner only).
local function syncLocalPlayerAllyVisualTag(display: Instance, serverPart: BasePart)
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local uid = serverPart:GetAttribute("SummonOwnerUserId")
	if typeof(uid) ~= "number" or uid ~= lp.UserId then
		if CollectionService:HasTag(display, "ally") then
			CollectionService:RemoveTag(display, "ally")
		end
		return
	end
	if not CollectionService:HasTag(display, "ally") then
		CollectionService:AddTag(display, "ally")
	end
end

local function destroyTrackFully(trackKey: string)
	destroyDisplayVisualOnly(trackKey)
	local a = vizAnchors[trackKey]
	if a then
		a:Destroy()
		vizAnchors[trackKey] = nil
	end
	smoothPos[trackKey] = nil
	smoothCFrame[trackKey] = nil
	lastServerPos[trackKey] = nil
	lastAssetKey[trackKey] = nil
	lastVerbosePerTrackAt[trackKey] = nil
end

local function smoothCloneSuffix(trackKey: string): string
	return (string.gsub(trackKey, "^Summon_", ""))
end

local function ensureVizAnchor(trackKey: string): BasePart
	local a = vizAnchors[trackKey]
	if a and a.Parent then
		return a
	end
	local p = Instance.new("Part")
	p.Name = "VizAnchor_" .. smoothCloneSuffix(trackKey)
	p.Size = Vector3.one * 0.15
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = ensureLocalFolder()
	vizAnchors[trackKey] = p
	return p
end

local function createSphereFallback(trackKey: string, serverPart: BasePart, anchor: BasePart): Part
	local logical = summonEntityIdOf(serverPart)
	local part = Instance.new("Part")
	part.Name = "SummonSmooth_" .. smoothCloneSuffix(trackKey)
	if logical then
		part:SetAttribute("SummonEntityId", logical)
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = isLocalSummonOwner(serverPart)
	part.CastShadow = true
	part.Size = serverPart.Size
	part.Color = serverPart.Color
	part.Material = serverPart.Material
	part.Shape = serverPart.Shape
	part.Transparency = 0
	part.Parent = anchor
	part.CFrame = anchor.CFrame
	return part
end

local function createModelDisplay(trackKey: string, serverPart: BasePart, assetName: string, anchor: BasePart): Model?
	local template = findTemplateModel(assetName)
	if not template then
		return nil
	end
	local logical = summonEntityIdOf(serverPart)
	local clone = template:Clone()
	clone.Name = "SummonSmooth_" .. smoothCloneSuffix(trackKey)
	if logical then
		clone:SetAttribute("SummonEntityId", logical)
	end
	prepareClonedModel(clone, serverPart)
	clone.Parent = anchor
	clone:PivotTo(anchor.CFrame)
	applyHpFadeOnModel(clone, serverPart)
	return clone
end

local function getOrCreateDisplay(trackKey: string, serverPart: BasePart, anchor: BasePart): Instance
	local asset = visualAssetKey(serverPart)
	--- Include `SummonEntityId` so battle switches always rebuild when the active row changes, even if two defs mapped to the same asset name.
	local logical = summonEntityIdOf(serverPart) or ""
	local key = trackKey .. "\0" .. asset .. "\0" .. logical
	if lastAssetKey[trackKey] ~= key then
		local tpl = findTemplateModel(asset)
		local tplStr = if tpl then ("yes:" .. asset) else ("MISSING:" .. asset)
		if isSummonVisualDebugEnabled() then
			print(
				("[SummonVisualSmoother DEBUG] display key changed track=%s old=%s new=%s rawAttrVisual=%s rawAttrEntity=%s template=%s"):format(
					trackKey,
					tostring(lastAssetKey[trackKey]),
					key,
					tostring(serverPart:GetAttribute("SummonVisualAsset")),
					tostring(serverPart:GetAttribute("SummonEntityId")),
					tplStr
				)
			)
		end
		local bt = Workspace:GetAttribute("DebugSummonBattleOrbTrace")
		if bt == true or bt == 1 then
			print(
				("[OrbTrace CLIENT display_swap] track=%s newKey=%s rawVisual=%s rawEntity=%s template=%s"):format(
					trackKey,
					key,
					tostring(serverPart:GetAttribute("SummonVisualAsset")),
					tostring(serverPart:GetAttribute("SummonEntityId")),
					tplStr
				)
			)
		end
		destroyDisplayVisualOnly(trackKey)
		lastAssetKey[trackKey] = key
	end

	local existing = displays[trackKey]
	if existing and existing.Parent then
		if existing:IsA("Model") then
			return existing
		end
		--- Sphere fallback from missing RS templates; upgrade when `SummonA`/`B`/`C` becomes available.
		if findTemplateModel(asset) then
			destroyDisplayVisualOnly(trackKey)
			lastAssetKey[trackKey] = nil
		else
			return existing
		end
	end

	local model = createModelDisplay(trackKey, serverPart, asset, anchor)
	if model then
		displays[trackKey] = model
		return model
	end

	local part = createSphereFallback(trackKey, serverPart, anchor)
	displays[trackKey] = part
	return part
end

local function onRenderStepped(dt: number)
	local cfg = SummonFollowerConfig.get()
	local tau = math.max(1e-3, cfg.clientSummonVisualFollowTauSec)
	local alpha = 1 - math.exp(-dt / tau)

	local active: { [string]: boolean } = {}
	local folder = summonFolder()
	if not folder then
		local all: { [string]: boolean } = {}
		for k in pairs(displays) do
			all[k] = true
		end
		for k in pairs(vizAnchors) do
			all[k] = true
		end
		for k in pairs(all) do
			destroyTrackFully(k)
		end
		return
	end

	for _, inst in folder:GetChildren() do
		if isTrackedServerOrb(inst) then
			local serverPart = inst :: BasePart
			local trackKey = displayTrackKey(serverPart)
			active[trackKey] = true
			serverPart.LocalTransparencyModifier = 1

			local target = serverPart.Position
			local prevSample = lastServerPos[trackKey]
			local serverJump = if prevSample then (target - prevSample).Magnitude else 0
			if serverJump > TELEPORT_SNAP_STUDS then
				smoothPos[trackKey] = target
				smoothCFrame[trackKey] = serverPart.CFrame
			else
				local prev = smoothPos[trackKey]
				if not prev then
					smoothPos[trackKey] = target
					smoothCFrame[trackKey] = serverPart.CFrame
				else
					smoothPos[trackKey] = prev:Lerp(target, alpha)
				end
			end
			lastServerPos[trackKey] = target
			local pos = smoothPos[trackKey] :: Vector3

			local scf = serverPart.CFrame
			local targetCf = CFrame.fromMatrix(pos, scf.XVector, scf.YVector, scf.ZVector)
			local prevCf = smoothCFrame[trackKey]
			if prevCf then
				targetCf = prevCf:Lerp(targetCf, alpha)
			end
			smoothCFrame[trackKey] = targetCf

			local anchor = ensureVizAnchor(trackKey)
			anchor.CFrame = targetCf
			local logical = summonEntityIdOf(serverPart)
			if logical then
				anchor:SetAttribute("SummonEntityId", logical)
			end

			local display = getOrCreateDisplay(trackKey, serverPart, anchor)
			if logical then
				display:SetAttribute("SummonEntityId", logical)
			end
			syncLocalPlayerAllyVisualTag(display, serverPart)

			if display:IsA("Model") then
				display:PivotTo(anchor.CFrame)
				applyHpFadeOnModel(display, serverPart)
			else
				local p = display :: Part
				p.CFrame = anchor.CFrame
				p.Transparency = 0
				p.Size = serverPart.Size
				p.Color = serverPart.Color
				p.Material = serverPart.Material
				p.Shape = serverPart.Shape
				p.CastShadow = serverPart.CastShadow
			end

			if isSummonVisualDebugVerbose() then
				local now = os.clock()
				local t0 = lastVerbosePerTrackAt[trackKey] or 0
				if now - t0 >= 0.25 then
					lastVerbosePerTrackAt[trackKey] = now
					local d = displays[trackKey]
					local dinfo = "nil"
					if d then
						dinfo = if d.Parent then (`{d.ClassName}:{d.Name}`) else "orphan_no_parent"
					end
					local asset = visualAssetKey(serverPart)
					local tplOk = findTemplateModel(asset) ~= nil
					print(
						("[SummonVisualSmoother VERBOSE] tracked name=%s tagSummon=%s ownerUid=%s attrVisual=%s attrEntity=%s lastKey=%s display=%s templateOk=%s anchor=%s"):format(
							serverPart.Name,
							tostring(CollectionService:HasTag(serverPart, "summon")),
							tostring(serverPart:GetAttribute("SummonOwnerUserId")),
							tostring(serverPart:GetAttribute("SummonVisualAsset")),
							tostring(serverPart:GetAttribute("SummonEntityId")),
							tostring(lastAssetKey[trackKey]),
							dinfo,
							tostring(tplOk),
							anchor.Name
						)
					)
				end
			end
		end
	end

	if isSummonVisualDebugVerbose() then
		local now = os.clock()
		if now - lastVerboseFolderDumpAt >= 1.0 then
			lastVerboseFolderDumpAt = now
			local nBase = 0
			for _, ch in folder:GetChildren() do
				if ch:IsA("BasePart") then
					nBase += 1
					local sp = ch :: BasePart
					if isTrackedServerOrb(sp) then
						print(("[SummonVisualSmoother VERBOSE] scan name=%s -> TRACKED"):format(sp.Name))
					else
						print(
							("[SummonVisualSmoother VERBOSE] scan name=%s -> SKIP(%s) entity=%s owner=%s tagSummon=%s"):format(
								sp.Name,
								whyOrbSkipped(sp),
								tostring(sp:GetAttribute("SummonEntityId")),
								tostring(sp:GetAttribute("SummonOwnerUserId")),
								tostring(CollectionService:HasTag(sp, "summon"))
							)
						)
					end
				end
			end
			print(("[SummonVisualSmoother VERBOSE] folder=%s BasePart_count=%d"):format(folder:GetFullName(), nBase))
		end
	end

	local stale: { [string]: boolean } = {}
	for k in pairs(displays) do
		stale[k] = true
	end
	for k in pairs(vizAnchors) do
		stale[k] = true
	end
	for k in pairs(stale) do
		if not active[k] then
			destroyTrackFully(k)
		end
	end
end

local function resetServerOrbLocalTransparency()
	for _, tagged in CollectionService:GetTagged("summon") do
		if tagged:IsA("BasePart") then
			local par = tagged.Parent
			if par and par.Name == SERVER_FOLDER_NAME then
				tagged.LocalTransparencyModifier = 0
			end
		end
	end
end

local SummonVisualSmoother = {}

function SummonVisualSmoother.start()
	if janitor then
		return
	end
	local j = Janitor.new()
	janitor = j
	j:Add(RunService.RenderStepped:Connect(onRenderStepped), "Disconnect")
	j:Add(function()
		resetServerOrbLocalTransparency()
		local all: { [string]: boolean } = {}
		for k in pairs(displays) do
			all[k] = true
		end
		for k in pairs(vizAnchors) do
			all[k] = true
		end
		for k in pairs(all) do
			destroyTrackFully(k)
		end
		local lf = Workspace:FindFirstChild(LOCAL_FOLDER_NAME)
		if lf and lf:IsA("Folder") then
			lf:Destroy()
		end
	end)
end

function SummonVisualSmoother.stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return SummonVisualSmoother
