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

	Server anchors are position/attribute drivers only and should not be ray-targetable. Smooth clones default
	`CanQuery=false`; the **local player's** active summon mesh uses **`CanQuery=true`** and **`summon` + `ally`**
	tags so card targeting / drag highlight hits the visible mesh (`ClientTargetSystem` + `HandApp`).
	server parts get `LocalTransparencyModifier = 1` while tracked.

	**Observers see the same farewell** — **every client** runs this script over **`SummonWorldVisuals`**; replicated
	orbs (**`SummonOwnerUserId`** + attrs) mirror on all machines. **Farewell dissolve** (fade → sink → destroy)
	therefore plays locally for witnesses as well as the owner — no separate `:FireAllClients` is required for **mesh**
	transparency/sink (**authoritative gameplay stays server**).

	Owner-only: **`summon` / `ally` ray tags** (`syncLocalPlayerAllyVisualTag`). Global particles may still need
	 **`BattlePlayVfx`** (or equivalent) fired from **`BattleNetwork`** if you must spawn server-owned emitters.

	**Client tracking:** `CollectionService` tags can replicate after the part; we also accept
	`SummonOwnerUserId` + `SummonEntityId` so the **same** replace path runs even before the tag arrives.
	Sphere fallbacks upgrade to RS models once templates exist.

	**Debug:** `Workspace:SetAttribute("DebugSummonWorldVisual", true)` — logs when display **cache key** changes.

	**Verbose:** `Workspace:SetAttribute("DebugSummonWorldVisualVerbose", true)` — every ~0.25s per tracked orb
	(attrs, tag, template, display class) + **every ~1s** a dump of all `SummonWorldVisuals` folder BaseParts (TRACKED vs SKIP reason).

	**Tags / highlight:** `summon` + `ally` are applied on the **display root** and, for the local owner’s **Model** mesh,
	on each **BasePart** descendant so rays and debug see tags on the actual mesh parts (not only the container).
	Server driver parts stay invisible locally via `LocalTransparencyModifier = 1` on the replicated part — unrelated to mesh transparency.

	**Tag debug:** `Workspace:SetAttribute("DebugSummonSmoothTags", true)` — throttled logs: root vs parts, `CanQuery`, tag counts.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local SummonFollowerConfig =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig"))
local HandSessionStore = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("HandSessionStore"))
local SummonSwitchOrbVfx = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("SummonSwitchOrbVfx"))

local SERVER_FOLDER_NAME = "SummonWorldVisuals"
local LOCAL_FOLDER_NAME = "_SummonVisualSmoothLocal"
local TELEPORT_SNAP_STUDS = 128

local janitor: any = nil
--- Cosmetic mesh (Model or Part) parented under `vizAnchors[trackKey]` when possible.
local displays: { [string]: Instance } = {}
--- Outgoing mesh **only**: **fade transparency → sink in world → destroy**. Same instance pulled off anchor (not a gameplay duplicate).
type FarewellDissolveEntry = {
	inst: Instance,
	startedAt: number,
	duration: number,
	--- Transparency at dissolve start (**`deathHpTintSmoothed`** / sample); lerps **`→ 1`** on the same **`linear01`** timeline as sink.
	startTransparency: number,
	--- Frozen pose for death-style farewell (otherwise stays parented/following prior frame).
	freezeCf: CFrame?,
	sinkStuds: number?,
	--- Death-promote orb VFX cue — fired once dissolve completes (**`SummonSwitchOrbVfx`**).
	deferSwitchVfxToken: number?,
	--- Replicated **`SummonOwnerUserId`** on the server orb (so witnesses resolve the correct **`SummonWorldVisuals`** part).
	deferBurstOwnerUserId: number?,
}
local dissolvingOutgoing: { [string]: { FarewellDissolveEntry } } = {}
--- Invisible local anchor; CFrame = smoothed target; children are reparented / swapped on asset change.
local vizAnchors: { [string]: BasePart } = {}
local smoothPos: { [string]: Vector3 } = {}
local smoothCFrame: { [string]: CFrame } = {}
local lastServerPos: { [string]: Vector3 } = {}
local lastAssetKey: { [string]: string } = {}
local lastSwitchTransitionTokenByTrack: { [string]: number? } = {}
local lastVerboseFolderDumpAt: number = 0
local lastVerbosePerTrackAt: { [string]: number } = {}
local incomingFadeByTrack: { [string]: { startAt: number, duration: number } } = {}
--- Smoothed live-mesh **`BasePart.Transparency`** from 0 ⇄ dead tint (**`SummonFollowerConfig`** uses ~0.85 goal via **`hpDeadTintGoalT`**).
local deathHpTintSmoothed: { [string]: number } = {}
--- Dedupe **same-token** farewell enqueue (death hold / wipe share **`SummonOutgoingDeadSwitch`** bumps).
local lastFarewellEnqueueTokenByTrack: { [string]: number? } = {}

local function isSummonVisualDebugEnabled(): boolean
	local v = Workspace:GetAttribute("DebugSummonWorldVisual")
	return v == true or v == 1
end

local function isSummonVisualDebugVerbose(): boolean
	local v = Workspace:GetAttribute("DebugSummonWorldVisualVerbose")
	return v == true or v == 1
end

local function isSummonSmoothTagsDebugEnabled(): boolean
	local v = Workspace:GetAttribute("DebugSummonSmoothTags")
	return v == true or v == 1
end

local lastTagDebugPrintAt: { [string]: number } = {}

local function stripSummonAllyTagsFromSubtree(root: Instance)
	for _, inst in root:GetDescendants() do
		if CollectionService:HasTag(inst, "ally") then
			CollectionService:RemoveTag(inst, "ally")
		end
		if CollectionService:HasTag(inst, "summon") then
			CollectionService:RemoveTag(inst, "summon")
		end
	end
	if CollectionService:HasTag(root, "ally") then
		CollectionService:RemoveTag(root, "ally")
	end
	if CollectionService:HasTag(root, "summon") then
		CollectionService:RemoveTag(root, "summon")
	end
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

local SEP = "\0"

--- `lastAssetKey[track]` is `track .. SEP .. asset .. SEP .. logical`
local function parseLogicalFromStoredKey(trackKey: string, storedKey: string?): string?
	if not storedKey then
		return nil
	end
	local prefix = trackKey .. SEP
	if string.len(storedKey) <= string.len(prefix) or string.sub(storedKey, 1, string.len(prefix)) ~= prefix then
		return nil
	end
	local rest = string.sub(storedKey, string.len(prefix) + 1)
	local cut = string.find(rest, SEP, 1, true)
	if not cut then
		return nil
	end
	return string.sub(rest, cut + 1)
end

local function isOutgoingSummonDeathVisual(oldLogicalId: string): boolean
	if oldLogicalId == "" or string.sub(oldLogicalId, 1, 8) == "ambient_" then
		return false
	end
	local view = HandSessionStore.getBattleView()
	if not view.battleSessionId then
		return false
	end
	local row = view.summonByEntityId[oldLogicalId]
	return row ~= nil and typeof(row.hpCurrent) == "number" and row.hpCurrent <= 0
end

local function visualAssetKey(serverPart: BasePart): string
	local v = serverPart:GetAttribute("SummonVisualAsset")
	if typeof(v) == "string" and v ~= "" then
		return v
	end
	return ""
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

--- Target **`Transparency`** when HP says dead (instant goal the smoother approaches).
local function hpDeadTintGoalT(serverPart: BasePart): number
	local hpC = serverPart:GetAttribute("SummonHpCurrent")
	local dead = typeof(hpC) == "number" and hpC <= 0
	return if dead then 0.85 else 0
end

local function stepDeathHpTintSmoothed(trackKey: string, serverPart: BasePart, dtSec: number): number
	local goal = hpDeadTintGoalT(serverPart)
	local prev = deathHpTintSmoothed[trackKey]
	if typeof(prev) ~= "number" then
		--- Visible start; lerps toward **`goal`** (avoids snapping to **`0.85`** on KO or new dead row).
		prev = 0
	end
	local tau = math.max(1e-2, SummonFollowerConfig.get().clientSummonHpDeadTintTweenSec)
	local blend = 1 - math.exp(-dtSec / tau)
	prev = math.clamp(prev + (goal - prev) * blend, 0, 1)
	deathHpTintSmoothed[trackKey] = prev
	return prev
end

local function orbHpIsDeadFromAttributes(serverPart: BasePart): boolean
	local hpC = serverPart:GetAttribute("SummonHpCurrent")
	return typeof(hpC) == "number" and hpC <= 0
end

local function serverSaysOutgoingDeadSwitch(serverPart: BasePart): boolean
	local v = serverPart:GetAttribute("SummonOutgoingDeadSwitch")
	return v == true or v == 1
end

--- Replicated orb says KO + death switch lane: **no tethered follower** — only **farewell dissolve** (**`dissolvingOutgoing`**).
local function shouldSkipTetheredCompanionDisplay(serverPart: BasePart): boolean
	return serverSaysOutgoingDeadSwitch(serverPart) and orbHpIsDeadFromAttributes(serverPart)
end

local function readFarewellStartTransparency(trackKey: string, existing: Instance): number
	local sm = deathHpTintSmoothed[trackKey]
	if typeof(sm) == "number" then
		return math.clamp(sm, 0, 1)
	end
	local sample = 0
	if existing:IsA("Model") then
		for _, d in existing:GetDescendants() do
			if d:IsA("BasePart") then
				sample = math.max(sample, (d :: BasePart).Transparency)
			end
		end
	elseif existing:IsA("BasePart") then
		sample = (existing :: BasePart).Transparency
	end
	return math.clamp(sample, 0, 1)
end

type IncomingFadeSpec = { startAt: number, duration: number }

local function setDisplayTransparency(display: Instance, value: number)
	local t = math.clamp(value, 0, 1)
	if display:IsA("Model") then
		for _, d in display:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
				d.Transparency = t
			end
		end
	elseif display:IsA("BasePart") then
		local p = display :: BasePart
		p.LocalTransparencyModifier = 0
		p.Transparency = t
	end
end

local function beginFarewellDissolve(
	trackKey: string,
	existing: Instance,
	_serverPart: BasePart,
	switchTransitionToken: number,
	cfg: any,
	deathStyle: boolean,
	incomingFade: IncomingFadeSpec?
)
	local startT = readFarewellStartTransparency(trackKey, existing)
	deathHpTintSmoothed[trackKey] = nil
	local outDur = if deathStyle then math.max(0.01, cfg.clientSummonDeathFadeSec)
		else math.max(0.01, cfg.clientSummonSwitchFadeOutSec)
	local freezeCf: CFrame? = nil
	local sinkS: number? = nil
	if deathStyle then
		stripSummonAllyTagsFromSubtree(existing)
		freezeCf = if existing:IsA("Model") then existing:GetPivot() else (existing :: BasePart).CFrame
		sinkS = cfg.clientSummonDeathSinkStuds
		existing.Parent = ensureLocalFolder()
	else
		stripSummonAllyTagsFromSubtree(existing)
	end
	dissolvingOutgoing[trackKey] = dissolvingOutgoing[trackKey] or {}
	local deferFarewellBurst = deathStyle == true and _serverPart:GetAttribute("SummonDeferSwitchBurstAfterFarewell") == true
	local deferTok: number? = if deferFarewellBurst then switchTransitionToken else nil
	local rawOwner = _serverPart:GetAttribute("SummonOwnerUserId")
	local deferOwnerUid: number? = if deferFarewellBurst and typeof(rawOwner) == "number" then rawOwner else nil
	if deferFarewellBurst and isLocalSummonOwner(_serverPart) then
		SummonSwitchOrbVfx.armDeathFarewellDeferredSwitchBurstHandQuiet()
	end
	setDisplayTransparency(existing, startT)
	table.insert(dissolvingOutgoing[trackKey], {
		inst = existing,
		startedAt = os.clock(),
		duration = outDur,
		startTransparency = startT,
		freezeCf = freezeCf,
		sinkStuds = sinkS,
		deferSwitchVfxToken = deferTok,
		deferBurstOwnerUserId = deferOwnerUid,
	})
	if incomingFade then
		incomingFadeByTrack[trackKey] = incomingFade
	else
		incomingFadeByTrack[trackKey] = nil
	end
	lastFarewellEnqueueTokenByTrack[trackKey] = switchTransitionToken
	displays[trackKey] = nil
end

local function destroyDisplayVisualOnly(trackKey: string)
	local inst = displays[trackKey]
	if inst then
		stripSummonAllyTagsFromSubtree(inst)
		inst:Destroy()
		displays[trackKey] = nil
	end
end

--- `ally` + `summon` on smooth clone root **and** on each `BasePart` under a Model (local owner) so hits land on mesh parts with tags; `pickSummonFromPartTree` still walks ancestors.
local function syncLocalPlayerAllyVisualTag(display: Instance, serverPart: BasePart, trackKey: string)
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local uid = serverPart:GetAttribute("SummonOwnerUserId")
	if typeof(uid) ~= "number" or uid ~= lp.UserId then
		stripSummonAllyTagsFromSubtree(display)
		return
	end
	if not CollectionService:HasTag(display, "ally") then
		CollectionService:AddTag(display, "ally")
	end
	if not CollectionService:HasTag(display, "summon") then
		CollectionService:AddTag(display, "summon")
	end
	if display:IsA("Model") then
		for _, d in display:GetDescendants() do
			if d:IsA("BasePart") then
				if not CollectionService:HasTag(d, "ally") then
					CollectionService:AddTag(d, "ally")
				end
				if not CollectionService:HasTag(d, "summon") then
					CollectionService:AddTag(d, "summon")
				end
			end
		end
	end

	if isSummonSmoothTagsDebugEnabled() then
		local now = os.clock()
		local t0 = lastTagDebugPrintAt[trackKey] or 0
		if now - t0 >= 0.75 then
			lastTagDebugPrintAt[trackKey] = now
			local meshInfo: string
			if display:IsA("Model") then
				local nPart, nQuery, nTaggedSummon = 0, 0, 0
				for _, d in display:GetDescendants() do
					if d:IsA("BasePart") then
						nPart += 1
						local bp = d :: BasePart
						if bp.CanQuery then
							nQuery += 1
						end
						if CollectionService:HasTag(bp, "summon") then
							nTaggedSummon += 1
						end
					end
				end
				meshInfo = `descBaseParts={nPart} canQuery={nQuery} partsWithSummonTag={nTaggedSummon}`
			else
				local bp = display :: BasePart
				meshInfo = `singlePart canQuery={bp.CanQuery} summonTag={CollectionService:HasTag(bp, "summon")}`
			end
			print(
				("[SummonSmoothTags DEBUG] track=%s display=%s:%s rootSummon=%s rootAlly=%s %s entityId=%s owner=%s"):format(
					trackKey,
					display.ClassName,
					display.Name,
					tostring(CollectionService:HasTag(display, "summon")),
					tostring(CollectionService:HasTag(display, "ally")),
					meshInfo,
					tostring(display:GetAttribute("SummonEntityId")),
					tostring(display:GetAttribute("SummonOwnerUserId"))
				)
			)
		end
	end
end

local function destroyTrackFully(trackKey: string)
	destroyDisplayVisualOnly(trackKey)
	local diss = dissolvingOutgoing[trackKey]
	if diss then
		for _, g in diss do
			if g.inst and g.inst.Parent then
				g.inst:Destroy()
			end
		end
		dissolvingOutgoing[trackKey] = nil
	end
	incomingFadeByTrack[trackKey] = nil
	lastTagDebugPrintAt[trackKey] = nil
	local a = vizAnchors[trackKey]
	if a then
		a:Destroy()
		vizAnchors[trackKey] = nil
	end
	smoothPos[trackKey] = nil
	smoothCFrame[trackKey] = nil
	lastServerPos[trackKey] = nil
	lastAssetKey[trackKey] = nil
	lastSwitchTransitionTokenByTrack[trackKey] = nil
	lastVerbosePerTrackAt[trackKey] = nil
	deathHpTintSmoothed[trackKey] = nil
	lastFarewellEnqueueTokenByTrack[trackKey] = nil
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
	setDisplayTransparency(clone, 0)
	return clone
end

local function getOrCreateDisplay(trackKey: string, serverPart: BasePart, anchor: BasePart): Instance?
	local cfg = SummonFollowerConfig.get()
	local asset = visualAssetKey(serverPart)
	local switchTransitionToken = serverPart:GetAttribute("SummonSwitchTransitionToken")
	local prevSwitchTransitionToken = lastSwitchTransitionTokenByTrack[trackKey]
	local shouldAnimateSwitch = typeof(switchTransitionToken) == "number"
		and (prevSwitchTransitionToken == nil or math.abs(switchTransitionToken - prevSwitchTransitionToken) > 1e-6)
	if typeof(switchTransitionToken) == "number" then
		lastSwitchTransitionTokenByTrack[trackKey] = switchTransitionToken
	end

	if shouldSkipTetheredCompanionDisplay(serverPart) then
		local existingForDeath = displays[trackKey]
		local logicalDead = summonEntityIdOf(serverPart) or ""
		if
			shouldAnimateSwitch
			and existingForDeath
			and existingForDeath.Parent
			and typeof(switchTransitionToken) == "number"
			and switchTransitionToken ~= lastFarewellEnqueueTokenByTrack[trackKey]
		then
			local storedKey = lastAssetKey[trackKey]
			local oldLogical = parseLogicalFromStoredKey(trackKey, storedKey)
			if oldLogical == logicalDead and logicalDead ~= "" then
				beginFarewellDissolve(trackKey, existingForDeath, serverPart, switchTransitionToken, cfg, true, nil)
			end
		end
		return nil
	end

	--- Include `SummonEntityId` so battle switches always rebuild when the active row changes, even if two defs mapped to the same asset name.
	local logical = summonEntityIdOf(serverPart) or ""
	local key = trackKey .. SEP .. asset .. SEP .. logical
	if lastAssetKey[trackKey] ~= key then
		deathHpTintSmoothed[trackKey] = nil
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
		local existing = displays[trackKey]
		if existing and existing.Parent then
			if shouldAnimateSwitch and typeof(switchTransitionToken) == "number" then
				local serverSaysOutgoingDead = serverSaysOutgoingDeadSwitch(serverPart)
				local oldLogicalId = parseLogicalFromStoredKey(trackKey, lastAssetKey[trackKey])
				local deathOut = oldLogicalId ~= nil and oldLogicalId ~= "" and oldLogicalId ~= logical
					and (serverSaysOutgoingDead or isOutgoingSummonDeathVisual(oldLogicalId :: string))
				local outDurDeath = math.max(0.01, cfg.clientSummonDeathFadeSec)
				if deathOut then
					beginFarewellDissolve(trackKey, existing, serverPart, switchTransitionToken, cfg, true, {
						startAt = os.clock() + outDurDeath,
						duration = math.max(0.01, cfg.clientSummonSwitchFadeInSec),
					})
				else
					beginFarewellDissolve(trackKey, existing, serverPart, switchTransitionToken, cfg, false, {
						startAt = os.clock() + math.max(0, cfg.clientSummonSwitchFadeInDelaySec),
						duration = math.max(0.01, cfg.clientSummonSwitchFadeInSec),
					})
				end
			else
				stripSummonAllyTagsFromSubtree(existing)
				existing:Destroy()
				incomingFadeByTrack[trackKey] = nil
			end
			if displays[trackKey] ~= nil then
				displays[trackKey] = nil
			end
		else
			destroyDisplayVisualOnly(trackKey)
			incomingFadeByTrack[trackKey] = nil
		end
		lastAssetKey[trackKey] = key
	end

	local existing = displays[trackKey]
	if existing and existing.Parent then
		if existing:IsA("Model") then
			return existing
		end
		--- Sphere fallback from missing RS templates; upgrades automatically once a real template is available.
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
		setDisplayTransparency(model, 1)
		return model
	end

	local part = createSphereFallback(trackKey, serverPart, anchor)
	displays[trackKey] = part
	setDisplayTransparency(part, 1)
	return part
end

local function onRenderStepped(dt: number)
	local cfg = SummonFollowerConfig.get()
	local tau = math.max(1e-3, cfg.clientSummonVisualFollowTauSec)
	local alpha = 1 - math.exp(-dt / tau)

	local active: { [string]: boolean } = {}
	local now = os.clock()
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
			if display then
				if logical then
					display:SetAttribute("SummonEntityId", logical)
				end
				local ownUid = serverPart:GetAttribute("SummonOwnerUserId")
				if typeof(ownUid) == "number" then
					display:SetAttribute("SummonOwnerUserId", ownUid)
				end
				syncLocalPlayerAllyVisualTag(display, serverPart, trackKey)

				local tintLive = stepDeathHpTintSmoothed(trackKey, serverPart, dt)
				if display:IsA("Model") then
					display:PivotTo(anchor.CFrame)
					setDisplayTransparency(display, tintLive)
				else
					local p = display :: Part
					p.CFrame = anchor.CFrame
					p.Transparency = tintLive
					p.Size = serverPart.Size
					p.Color = serverPart.Color
					p.Material = serverPart.Material
					p.Shape = serverPart.Shape
					p.CastShadow = serverPart.CastShadow
				end
				local fade = incomingFadeByTrack[trackKey]
				if fade then
					local alphaFade = math.clamp((now - fade.startAt) / fade.duration, 0, 1)
					setDisplayTransparency(display, 1 + (tintLive - 1) * alphaFade)
					if alphaFade >= 1 then
						incomingFadeByTrack[trackKey] = nil
					end
				end
			end

			if isSummonVisualDebugVerbose() then
				local now = os.clock()
				local t0 = lastVerbosePerTrackAt[trackKey] or 0
				if now - t0 >= 0.25 then
					lastVerbosePerTrackAt[trackKey] = now
					local d = displays[trackKey]
					local dinfo = "nil"
					if d then
						dinfo = if d.Parent then `{d.ClassName}:{d.Name}` else "orphan_no_parent"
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

	for trackKey, dissList in pairs(dissolvingOutgoing) do
		local i = 1
		while i <= #dissList do
			local g = dissList[i]
			if not g.inst or g.inst.Parent == nil then
				table.remove(dissList, i)
				continue
			end
			local linear01 = math.clamp((now - g.startedAt) / math.max(0.01, g.duration), 0, 1)
			local startT = g.startTransparency
			local tVis = math.clamp(startT + (1 - startT) * linear01, 0, 1)
			local dc = g.freezeCf
			local ds = g.sinkStuds
			if dc and typeof(ds) == "number" then
				local yOff = ds * linear01
				local pos = dc.Position + Vector3.new(0, -yOff, 0)
				local sunk = CFrame.fromMatrix(pos, dc.XVector, dc.YVector, dc.ZVector)
				if g.inst:IsA("Model") then
					g.inst:PivotTo(sunk)
				elseif g.inst:IsA("BasePart") then
					local bp = g.inst :: BasePart
					bp.CFrame = sunk
				end
			end
			setDisplayTransparency(g.inst, tVis)
			if linear01 >= 1 then
				local deferTok = g.deferSwitchVfxToken
				local deferOwner = g.deferBurstOwnerUserId
				if typeof(deferTok) == "number" and typeof(deferOwner) == "number" then
					SummonSwitchOrbVfx.playDeferredAfterDeathFade(deferTok, deferOwner)
				end
				g.inst:Destroy()
				table.remove(dissList, i)
			else
				i += 1
			end
		end
		if #dissList == 0 then
			dissolvingOutgoing[trackKey] = nil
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
	for k in pairs(dissolvingOutgoing) do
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
