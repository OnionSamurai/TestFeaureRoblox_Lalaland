--!strict
--[[
	Server-owned **invisible** summon driver per player (replicated) — one stable anchor per character.
	This is the server side of the **same replace mechanic** as `SummonVisualSmoother`: one part per player,
	attributes swap for battle vs OOB; clients never get a new track key on switch.

	- **Stable part id** `wmcompanion_<userId>`: never destroyed on summon *switch*; only attributes change.
	  It is not ray-targetable; clients target/highlight the visible smooth clone instead.
	- **Motion layout id** `pl_wmv_<userId>`: passed to `SummonFollowerLayout.computeIdealCFrame` so the figure‑8
	  path stays **continuous** (same curve in battle and overworld — only attributes differ across battle ↔ ambient).
	- **SummonEntityId** attribute: real active summon row id in battle; `ambient_<userId>` out of battle
	  (raycast / VFX / targeting).
	- **SummonVisualAsset**: from summon def `worldVisualAsset` when set; no placeholder mapping;
	  battle uses session active row; overworld uses profile `activeSummonId`.

	Clients clone RS models in `SummonVisualSmoother` (keys off **server part Name** so the smooth
	clone is not recreated every switch).

	**Debug:** `Workspace:SetAttribute("DebugSummonWorldVisual", true)` — print only when orb state **changes**.

	**Verbose:** `Workspace:SetAttribute("DebugSummonWorldVisualVerbose", true)` — **every** companion update
	(~`worldVisualTargetFps` Hz per player) with session id, summon row count, resolved asset, attrs (use briefly; spammy).

	**Battle switch orb trace:** `Workspace:SetAttribute("DebugSummonBattleOrbTrace", true)` — two lines per battle
	switch: orb attrs **before** `syncCompanionVisualNow` vs **after** (confirms server wrote `SummonVisualAsset` / `SummonEntityId`).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local SummonFollowerConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig")
)
local SummonFollowerLayout = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Summon"):WaitForChild("SummonFollowerLayout")
)
local BattleProfile = require(script.Parent:WaitForChild("BattleProfile"))
local CatalogIndex = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

export type Provider = {
	eachBattleSession: (cb: (sessionId: string, session: any) -> ()) -> (),
	isPlayerInBattle: (player: Player) -> boolean,
	--- When set, resolves the session for **any** participant so world visuals track in-battle roster (not only `session.player`).
	getBattleSessionForPlayer: ((player: Player) -> any?)?,
}

--- Must be declared **before** `findSessionForPlayer` — that helper closes over it; a later `local` would leave
--- the name as a nil global at parse/strict scope and `findSessionForPlayer` would always bail (`prov == nil`).
local provider: Provider? = nil

local FOLDER_NAME = "SummonWorldVisuals"

local function companionPartKey(userId: number): string
	return ("wmcompanion_%d"):format(userId)
end

--- Stable string for `computeIdealCFrame` so motion does not reset when summon entity id changes.
local function motionLayoutIdForPlayer(userId: number): string
	return ("pl_wmv_%d"):format(userId)
end

local function baseVisualModelExists(name: string): boolean
	if name == "" then
		return false
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return false
	end
	local summons = assets:FindFirstChild("Summons")
	if not summons then
		return false
	end
	local base = summons:FindFirstChild("Base")
	if not base then
		return false
	end
	local model = base:FindFirstChild(name)
	return model ~= nil and model:IsA("Model")
end

local function visualAssetForSummonDef(defId: string): string
	if defId == "" then
		return ""
	end
	local sdef = SummonDefs.get(defId) :: any
	if sdef then
		local w = sdef.worldVisualAsset
		if typeof(w) == "string" and w ~= "" and baseVisualModelExists(w) then
			return w
		end
	end
	return ""
end

local function findSessionForPlayer(plr: Player): any
	local prov = provider
	if not prov then
		return nil
	end
	if prov.getBattleSessionForPlayer then
		local s = prov.getBattleSessionForPlayer(plr)
		if s then
			return s
		end
	end
	local found: any = nil
	prov.eachBattleSession(function(_sid: string, session: any)
		if session and session.player == plr then
			found = session
		end
	end)
	return found
end

local janitor: any = nil
local visualAccumSec = 0.0
local folder: Folder? = nil
local parts: { [string]: BasePart } = {}
--- When `Workspace.DebugSummonWorldVisual` is true: last printed signature per player (avoid log spam).
local summonWorldVisualDebugLastSig: { [number]: string } = {}

local function isSummonVisualDebugEnabled(): boolean
	local v = Workspace:GetAttribute("DebugSummonWorldVisual")
	return v == true or v == 1
end

local function isSummonVisualDebugVerbose(): boolean
	local v = Workspace:GetAttribute("DebugSummonWorldVisualVerbose")
	return v == true or v == 1
end

local function isBattleOrbTraceEnabled(): boolean
	local v = Workspace:GetAttribute("DebugSummonBattleOrbTrace")
	return v == true or v == 1
end

local function ensureFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = FOLDER_NAME
	f.Parent = Workspace
	folder = f
	return f
end

local function destroyPart(id: string)
	local p = parts[id]
	if p then
		p:Destroy()
		parts[id] = nil
	end
end

local function ensurePart(
	partKey: string,
	ownerUserId: number,
	hpCurrent: number,
	hpMax: number,
	visualAssetName: string,
	summonLogicalId: string
): BasePart
	local p = parts[partKey]
	if not p or not p.Parent then
		p = Instance.new("Part")
		p.Name = "Summon_" .. partKey
		p.Size = Vector3.new(2.2, 2.6, 2.2)
		p.Shape = Enum.PartType.Block
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(220, 160, 90)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p:SetAttribute("SummonOwnerUserId", ownerUserId)
		CollectionService:AddTag(p, "summon")
		p.Parent = ensureFolder()
		parts[partKey] = p
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p:SetAttribute("SummonEntityId", summonLogicalId)
	p:SetAttribute("SummonMotionLayoutId", motionLayoutIdForPlayer(ownerUserId))
	p:SetAttribute("SummonOwnerUserId", ownerUserId)
	p:SetAttribute("SummonHpCurrent", hpCurrent)
	p:SetAttribute("SummonHpMax", hpMax)
	p:SetAttribute("SummonVisualAsset", visualAssetName)
	return p
end

local function collectDesired(): { [string]: boolean }
	local want: { [string]: boolean } = {}
	local prov = provider
	if not prov then
		return want
	end
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			want[companionPartKey(plr.UserId)] = true
		end
	end
	return want
end

--- One player: create/update companion part attributes + CFrame (shared by heartbeat tick and immediate sync).
local function updateCompanionForPlayer(plr: Player, clock: number, want: { [string]: boolean }, prov: Provider)
	local partKey = companionPartKey(plr.UserId)
	if not want[partKey] then
		return
	end

	local char = plr.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hasHrp = hrp ~= nil and hrp:IsA("BasePart")

	local layoutId = motionLayoutIdForPlayer(plr.UserId)
	local inBattle = prov.isPlayerInBattle(plr)

	local summonLogicalId: string
	local hpC: number
	local hpM: number
	local asset: string
	local tracePath = "ambient"
	local traceSession = false
	local traceActiveId = ""
	local traceDefId = ""
	local sessionRef: any = nil

	if inBattle then
		tracePath = "battle"
		local session = findSessionForPlayer(plr)
		sessionRef = session
		traceSession = session ~= nil
		local nowSrv = Workspace:GetServerTimeNow()
		local holdUntil = if session then session._deathPromoteOrbPresentationAtServerTime else nil
		local holdEnt = if session and type(session._companionOrbHoldPresentSummonEntityId) == "string"
			then session._companionOrbHoldPresentSummonEntityId
			else nil
		local presentationHold =
			session and typeof(holdUntil) == "number" and nowSrv < holdUntil and type(holdEnt) == "string" and holdEnt ~= ""

		local activeId = if session and type(session.activeSummonEntityId) == "string" then session.activeSummonEntityId else nil
		local presentId = if presentationHold then holdEnt else activeId
		traceActiveId = if type(presentId) == "string" then presentId else ""

		local s: any = nil
		if type(presentId) == "string" and presentId ~= "" and session then
			local byId = session.summonById
			if type(byId) == "table" then
				s = (byId :: { [string]: any })[presentId]
			end
			if not s then
				local sums = session.summons
				if type(sums) == "table" then
					for _, row in sums :: { any } do
						if type(row) == "table" and row.summonEntityId == presentId then
							s = row
							break
						end
					end
				end
			end
		end
		local hpSnap = 0
		if s and type((s :: any).hpCurrent) == "number" then
			hpSnap = math.max(0, (s :: any).hpCurrent)
		end
		local showDeadHoldOrb = presentationHold == true and hpSnap <= 0
		if s and (hpSnap > 0 or showDeadHoldOrb) then
			tracePath = if showDeadHoldOrb then "battle_death_fade_hold" else "battle_active_row"
			summonLogicalId = presentId :: string
			hpC = hpSnap
			hpM = if type(s.hpMax) == "number" then s.hpMax else 1
			local defId = if type(s.summonDefId) == "string" then s.summonDefId else ""
			traceDefId = defId
			asset = visualAssetForSummonDef(defId)
		else
			tracePath = "battle_wait_active_row"
			destroyPart(partKey)
			return
		end
	else
		local equippedDefId = BattleProfile.resolveProfileActiveSummonDefId(plr)
		if not equippedDefId then
			tracePath = "ambient_wait_profile"
			destroyPart(partKey)
			return
		end
		summonLogicalId = ("ambient_%d"):format(plr.UserId)
		hpC = 1
		hpM = 1
		asset = visualAssetForSummonDef(equippedDefId)
	end

	local part = ensurePart(partKey, plr.UserId, hpC, hpM, asset, summonLogicalId)
	if isSummonVisualDebugEnabled() then
		local sig = table.concat({
			tracePath,
			tostring(inBattle),
			tostring(traceSession),
			traceActiveId,
			traceDefId,
			asset,
			summonLogicalId,
		}, "|")
		if summonWorldVisualDebugLastSig[plr.UserId] ~= sig then
			summonWorldVisualDebugLastSig[plr.UserId] = sig
			print(
				("[SummonWorldVisuals DEBUG] %s path=%s inBattle=%s sessionFound=%s activeId=%s rowDef=%s resolvedAsset=%s logicalId=%s part=%s attrVisual=%s attrEntity=%s"):format(
					plr.Name,
					tracePath,
					tostring(inBattle),
					tostring(traceSession),
					traceActiveId ~= "" and traceActiveId or "(none)",
					traceDefId ~= "" and traceDefId or "(none)",
					asset,
					summonLogicalId,
					part.Name,
					tostring(part:GetAttribute("SummonVisualAsset")),
					tostring(part:GetAttribute("SummonEntityId"))
				)
			)
		end
	end
	if isSummonVisualDebugVerbose() then
		local sid = if sessionRef and type(sessionRef.battleSessionId) == "string" then sessionRef.battleSessionId else "-"
		local nsum = -1
		if sessionRef and type(sessionRef.summons) == "table" then
			nsum = #(sessionRef.summons :: { any })
		end
		local hasSessionGetter = prov.getBattleSessionForPlayer ~= nil
		print(
			("[SummonWorldVisuals VERBOSE] player=%s inBattle=%s hasGetBattleSession=%s sessionFound=%s sid=%s summonRows=%d path=%s activeId=%s rowDef=%s asset=%s logical=%s partAttrVisual=%s partAttrEntity=%s partAttrHp=%s/%s"):format(
				plr.Name,
				tostring(inBattle),
				tostring(hasSessionGetter),
				tostring(traceSession),
				sid,
				nsum,
				tracePath,
				traceActiveId ~= "" and traceActiveId or "(none)",
				traceDefId ~= "" and traceDefId or "(none)",
				asset,
				summonLogicalId,
				tostring(part:GetAttribute("SummonVisualAsset")),
				tostring(part:GetAttribute("SummonEntityId")),
				tostring(part:GetAttribute("SummonHpCurrent")),
				tostring(part:GetAttribute("SummonHpMax"))
			)
		)
	end
	if hasHrp then
		local ideal = SummonFollowerLayout.computeIdealCFrame(hrp :: BasePart, layoutId, clock)
		part.CFrame = ideal
	end
end

local function tickVisuals(_dt: number)
	local prov = provider
	if not prov then
		return
	end
	local clock = os.clock()
	local want = collectDesired()

	local toRemove: { string } = {}
	for id in pairs(parts) do
		if not want[id] then
			table.insert(toRemove, id)
		end
	end
	for _, id in toRemove do
		destroyPart(id)
	end

	for _, plr in Players:GetPlayers() do
		updateCompanionForPlayer(plr, clock, want, prov)
	end
end

local function onHeartbeat(dt: number)
	local cfg = SummonFollowerConfig.get()
	local stepSec = 1 / math.clamp(cfg.worldVisualTargetFps, 1, 60)
	visualAccumSec += dt
	if visualAccumSec < stepSec then
		return
	end
	visualAccumSec -= stepSec
	tickVisuals(stepSec)
end

local SummonWorldVisuals = {}

function SummonWorldVisuals.configure(p: Provider)
	provider = p
end

--- Push companion orb attributes/CFrame **now** (e.g. right after `trySwitchSummon`). Heartbeat runs at low Hz only.
function SummonWorldVisuals.syncCompanionVisualNow(plr: Player)
	local prov = provider
	if not prov then
		return
	end
	local want = collectDesired()
	--- Ensure this player’s companion slot is updated even if `collectDesired` missed a frame (e.g. replication timing).
	want[companionPartKey(plr.UserId)] = true
	updateCompanionForPlayer(plr, os.clock(), want, prov)
end

--- Call with `DebugSummonBattleOrbTrace` on Workspace: logs replicated orb part attrs (or missing part).
function SummonWorldVisuals.logBattleOrbTrace(plr: Player, session: any, ctx: string, switchedToDef: string)
	if not isBattleOrbTraceEnabled() then
		return
	end
	local prov = provider
	local pk = companionPartKey(plr.UserId)
	local part: BasePart? = parts[pk]
	if not part or not part.Parent then
		local f = Workspace:FindFirstChild(FOLDER_NAME)
		if f and f:IsA("Folder") then
			local inst = f:FindFirstChild("Summon_" .. pk)
			if inst and inst:IsA("BasePart") then
				part = inst
			end
		end
	end
	local inB = if prov then prov.isPlayerInBattle(plr) else false
	local activeE = if session and type(session.activeSummonEntityId) == "string" then session.activeSummonEntityId else "nil"
	if part and part.Parent then
		print(
			("[OrbTrace SERVER %s] player=%s inBattle=%s sessionActive=%s switchedToDef=%s part=%s AttrVisual=%s AttrEntity=%s"):format(
				ctx,
				plr.Name,
				tostring(inB),
				activeE,
				switchedToDef,
				part.Name,
				tostring(part:GetAttribute("SummonVisualAsset")),
				tostring(part:GetAttribute("SummonEntityId"))
			)
		)
	else
		warn(("[OrbTrace SERVER %s] player=%s NO_ORB_PART (expected Workspace.%s.Summon_%s)"):format(ctx, plr.Name, FOLDER_NAME, pk))
	end
end

--- After `syncCompanionVisualNow`, read replicated companion part attrs (for logs). Returns nil if part missing.
function SummonWorldVisuals.getCompanionOrbAttrSummary(plr: Player): string?
	local pk = companionPartKey(plr.UserId)
	local part: BasePart? = parts[pk]
	if not part or not part.Parent then
		local f = Workspace:FindFirstChild(FOLDER_NAME)
		if f and f:IsA("Folder") then
			local inst = f:FindFirstChild("Summon_" .. pk)
			if inst and inst:IsA("BasePart") then
				part = inst
			end
		end
	end
	if not part or not part.Parent then
		return nil
	end
	return string.format(
		"SummonVisualAsset=%s SummonEntityId=%s",
		tostring(part:GetAttribute("SummonVisualAsset")),
		tostring(part:GetAttribute("SummonEntityId"))
	)
end

function SummonWorldVisuals.start()
	if janitor then
		return
	end
	janitor = Janitor.new()
	local function requestImmediateSync(plr: Player)
		task.defer(function()
			SummonWorldVisuals.syncCompanionVisualNow(plr)
		end)
		-- Profile/character replication can settle a bit later; a couple retries reduce first-spawn delay.
		task.delay(0.15, function()
			SummonWorldVisuals.syncCompanionVisualNow(plr)
		end)
		task.delay(0.45, function()
			SummonWorldVisuals.syncCompanionVisualNow(plr)
		end)
	end
	janitor:Add(RunService.Heartbeat:Connect(onHeartbeat), "Disconnect")
	for _, plr in Players:GetPlayers() do
		requestImmediateSync(plr)
		janitor:Add(
			plr.CharacterAdded:Connect(function()
				requestImmediateSync(plr)
			end),
			"Disconnect"
		)
	end
	janitor:Add(
		Players.PlayerAdded:Connect(function(plr: Player)
			requestImmediateSync(plr)
			janitor:Add(
				plr.CharacterAdded:Connect(function()
					requestImmediateSync(plr)
				end),
				"Disconnect"
			)
		end),
		"Disconnect"
	)
	janitor:Add(
		Players.PlayerRemoving:Connect(function(plr: Player)
			summonWorldVisualDebugLastSig[plr.UserId] = nil
			destroyPart(companionPartKey(plr.UserId))
		end),
		"Disconnect"
	)
	janitor:Add(function()
		for id in pairs(parts) do
			destroyPart(id)
		end
		if folder and folder.Parent then
			folder:Destroy()
		end
		folder = nil
		provider = nil
		visualAccumSec = 0.0
	end)
end

function SummonWorldVisuals.stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return SummonWorldVisuals
