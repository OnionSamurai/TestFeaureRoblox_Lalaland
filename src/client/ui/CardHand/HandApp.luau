--[[

	Full-screen layer: bottom hand + HUD.

	Server drives hand / energy / wheels (BattleStateUpdated).

	Drag: release fires BattlePlayCard; with an active encounter, ray uses **Include(host)** so only the
	session monster is hit (no baseplate). Fallback: allowlisted hit parts + punch-through world geometry.
	Dev: keys 1–3 cast mock spells (BattleCastSpell).

	Drag target highlight debug: set `Workspace.DebugCardDragTargetHighlight = true` — throttled prints for
	enemy / ally+summon / self branches (why character vs summon outline).

]]

local Players = game:GetService("Players")

local GuiService = game:GetService("GuiService")

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UserInputService = game:GetService("UserInputService")

local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HttpService = game:GetService("HttpService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Config = require(script.Parent:WaitForChild("CardHandConfig"))

local HandCard = require(script.Parent:WaitForChild("HandCard"))

local HandChrome = require(script.Parent:WaitForChild("HandChrome"))
local SpriteSheetHighlight = require(script.Parent:WaitForChild("SpriteSheetHighlight"))

local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))
local SessionStoreContext = require(script.Parent:WaitForChild("SessionStoreContext"))
local ClientTargetSystem = require(
	ReplicatedStorage:WaitForChild("Shared")
		:WaitForChild("Battle")
		:WaitForChild("Targeting")
		:WaitForChild("ClientTargetSystem")
)
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))
local AllyTaggedSummonPickClient = require(script.Parent:WaitForChild("AllyTaggedSummonPickClient"))

local SummonSwitchOrbVfx = require(script.Parent:WaitForChild("SummonSwitchOrbVfx"))

local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))
local BattleLastEnemyTarget = require(script.Parent:WaitForChild("BattleLastEnemyTarget"))
local Log = DebugLog.scope("HandApp")

local function isCardDragTargetHighlightDebug(): boolean
	local v = Workspace:GetAttribute("DebugCardDragTargetHighlight")
	if v == false or v == 0 then
		return false
	end
	if v == true or v == 1 then
		return true
	end
	-- Default ON in Studio for faster iteration; set attribute false to silence.
	return RunService:IsStudio()
end

--- World `Highlight` for drag targets: keep under `Workspace` so the `CardHand` full-screen `ScreenGui` does not stack over it (PlayerGui highlights can disappear while dragging).
local function ensureCardHandDragHighlightFolder(): Folder
	local existing = Workspace:FindFirstChild("CardHandDragHighlights")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "CardHandDragHighlights"
	f.Parent = Workspace
	return f
end

local function summonHealSetKeyCount(healSet: { [string]: boolean }): number
	local n = 0
	for _ in healSet do
		n += 1
	end
	return n
end

local DRAG_HIGHLIGHT_DEBUG_INTERVAL_SEC = 0.125 -- 8 Hz

--- Client-only smooth summon display (`SummonVisualSmoother` clone or sphere); server anchor uses `LocalTransparencyModifier = 1` so Highlight uses this.
local function summonSmoothGhostForHighlight(entityId: string): Instance?
	local smooth = Workspace:FindFirstChild("_SummonVisualSmoothLocal")
	if not smooth then
		return nil
	end
	local function isInvisibleVizAnchor(inst: Instance): boolean
		if not inst:IsA("BasePart") then
			return false
		end
		local bp = inst :: BasePart
		if not string.find(inst.Name, "VizAnchor_", 1, true) then
			return false
		end
		return bp.Transparency >= 1 and bp.CanQuery == false
	end
	--- Clone `Name` is `SummonSmooth_<trackSuffix>` (e.g. wmcompanion_uid), not always `SummonSmooth_<entityId>` — match attribute first.
	for _, ch in smooth:GetDescendants() do
		local a = ch:GetAttribute("SummonEntityId")
		if typeof(a) == "string" and a == entityId and not isInvisibleVizAnchor(ch) then
			return ch
		end
		if typeof(a) == "number" and tostring(a) == entityId and not isInvisibleVizAnchor(ch) then
			return ch
		end
	end
	-- If only anchor carried the attribute, use visible child display under that anchor.
	for _, ch in smooth:GetDescendants() do
		local a = ch:GetAttribute("SummonEntityId")
		local idMatch = (typeof(a) == "string" and a == entityId) or (typeof(a) == "number" and tostring(a) == entityId)
		if idMatch and isInvisibleVizAnchor(ch) then
			for _, child in ch:GetChildren() do
				if child:IsA("Model") or child:IsA("BasePart") then
					return child
				end
			end
		end
	end
	local byName = smooth:FindFirstChild("SummonSmooth_" .. entityId, true)
	if byName then
		return byName
	end
	return nil
end

local function summonEntityIdForHighlightLookup(raw: any): string?
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	if typeof(raw) == "number" then
		return tostring(raw)
	end
	return nil
end

--- Match the H-toggle mocktest: when the smooth summon is a Model, highlight the Model itself.
--- Some summon PrimaryParts are transparent/invisible roots, and a Highlight on that single part can disappear.
local function summonHighlightAdorneeFromPick(summonPick: { summonEntityId: any, hitPart: BasePart? }): Instance?
	local eid = summonEntityIdForHighlightLookup(summonPick.summonEntityId)
	local vis: Instance? = if eid then summonSmoothGhostForHighlight(eid) else nil
	if vis then
		if vis:IsA("Model") then
			return vis
		end
		if vis:IsA("BasePart") then
			return vis
		end
	end
	local hp = summonPick.hitPart
	if hp and hp.Parent then
		return hp
	end
	return nil
end

export type DragPayload = {

	index: number,

	--- Server card instance id (replicated).

	cardId: string,

	label: string,

	targetMode: string?,

	inputType: Enum.UserInputType,
}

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
	return UserInputService:GetMouseLocation()
end

--- Blend engine **ScreenPointToRay** (better toward top of view) with **ViewportPointToRay(mouse - GuiInset)**
--- (often better toward bottom). Weight moves from 0→1 as cursor Y goes down the viewport.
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

--- Single-part outline only when the hit is on a **session encounter** include root and resolves a `monster` tag.
local function dragTargetHighlightAdornee(
	targetId: string?,
	part: BasePart?,
	sessionHosts: { Instance }?,
	hasEncounter: boolean
): BasePart?
	if not hasEncounter or not targetId or not part or not sessionHosts or #sessionHosts == 0 then
		return nil
	end
	local host = MonsterEncounterHost.hostContainingPartAmong(part, sessionHosts)
	if not host then
		return nil
	end
	local skipOuter = Config.computeSkipOuterEncounterShell(host)
	if not Config.findTaggedMonsterTargetIdWithinHost(part, host, skipOuter) then
		return nil
	end
	if Config.shouldPierceCardRayHit(part) then
		return nil
	end
	if host:IsA("BasePart") then
		if part ~= host then
			return nil
		end
	elseif host:IsA("Model") then
		if not part:IsDescendantOf(host :: Model) then
			return nil
		end
	else
		return nil
	end
	return part
end

local activeCameraTween: Tween? = nil
local activeCameraValueConn: RBXScriptConnection? = nil
local activeCameraValue: CFrameValue? = nil

local function stopActiveCameraTween()
	if activeCameraTween then
		activeCameraTween:Cancel()
		activeCameraTween = nil
	end
	if activeCameraValueConn then
		activeCameraValueConn:Disconnect()
		activeCameraValueConn = nil
	end
	if activeCameraValue then
		activeCameraValue:Destroy()
		activeCameraValue = nil
	end
end

--- Fan center for engage camera: live host position in-session (matches `alignSessionEnemiesToPlayerSlots`);
--- otherwise `MonsterSlotFinalPos` / adornee for staggered pre-spawn.
local function collectSessionFanPoints(battle: HandSessionStore.BattleView): { Vector3 }
	local fanPoints: { Vector3 } = {}
	local sid = battle.battleSessionId
	for _, enemy in battle.enemies do
		if enemy.hpCurrent <= 0 then
			continue
		end
		local host = MonsterEncounterHost.findHostByBattleTargetIdAny(enemy.battleTargetId, sid)
		if not host then
			continue
		end
		local p = MonsterEncounterHost.getMonsterLayoutWorldPosition(host, sid)
		if p then
			table.insert(fanPoints, p)
		end
	end
	if #fanPoints == 0 and battle.monsterPreview then
		local host = MonsterEncounterHost.findHostByBattleTargetIdAny(
			battle.monsterPreview.battleTargetId,
			sid
		)
		if host then
			local p = MonsterEncounterHost.getMonsterLayoutWorldPosition(host, sid)
			if p then
				table.insert(fanPoints, p)
			end
		end
	end
	return fanPoints
end

local function focusCameraOnAnySessionMonster(battle: HandSessionStore.BattleView): boolean
	if Config.ENGAGE_CAMERA_ENABLED ~= true then
		return false
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return false
	end
	local char = Players.LocalPlayer.Character
	local head = if char then char:FindFirstChild("Head") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local headPos = nil :: Vector3?
	if head and head:IsA("BasePart") then
		headPos = head.Position
	elseif hrp and hrp:IsA("BasePart") then
		headPos = hrp.Position + Vector3.new(0, Config.ENGAGE_CAMERA_HEIGHT_OFFSET, 0)
	end
	if not headPos then
		return false
	end

	local fanPoints = collectSessionFanPoints(battle)
	if #fanPoints == 0 then
		return false
	end

	local fanCenter = Vector3.zero
	for _, p in fanPoints do
		fanCenter += p
	end
	fanCenter /= #fanPoints

	local camPos = cam.CFrame.Position
	local currentToHead = camPos - headPos
	if currentToHead.Magnitude <= 1e-3 then
		return false
	end
	local radius = currentToHead.Magnitude
	local toMonster = fanCenter - headPos
	if toMonster.Magnitude <= 1e-3 then
		return false
	end
	local dirToMonster = toMonster.Unit
	-- Lock-on line projection: camera, character, and monster share one vision line.
	local targetPos = headPos - dirToMonster * radius
	local targetCF = CFrame.lookAt(targetPos, fanCenter)
	stopActiveCameraTween()
	local tweenSec = math.max(0.05, Config.ENGAGE_CAMERA_TWEEN_SEC)
	local cfValue = Instance.new("CFrameValue")
	activeCameraValue = cfValue
	cfValue.Value = cam.CFrame
	activeCameraValueConn = cfValue:GetPropertyChangedSignal("Value"):Connect(function()
		local liveCam = Workspace.CurrentCamera
		if liveCam then
			liveCam.CFrame = cfValue.Value
		end
	end)
	local tween = TweenService:Create(
		cfValue,
		TweenInfo.new(tweenSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = targetCF }
	)
	activeCameraTween = tween
	tween.Completed:Once(function()
		stopActiveCameraTween()
	end)
	tween:Play()
	return true
end

local function handBarWidthFor(handMax: number): number
	return handMax * Config.CELL_WIDTH + math.max(0, handMax - 1) * Config.CELL_PADDING_X + Config.HAND_BAR_EXTRA_PAD
end

local function HandApp()
	local store = React.useContext(SessionStoreContext.Context)

	local function sessionMonsterHitParts(): { BasePart }
		local all = MonsterEncounterHost.collectMonsterHitParts()
		local view = store.getBattleView()
		if #all == 0 then
			return all
		end
		local roots: { Instance } = {}
		local seenRoots: { [Instance]: boolean } = {}
		for _, e in view.enemies do
			local r = MonsterEncounterHost.collectSessionMonsterIncludeRoots({
				monsterId = e.monsterId,
				battleTargetId = e.battleTargetId,
				battleSessionId = view.battleSessionId,
			})
			for _, h in r do
				if not seenRoots[h] then
					seenRoots[h] = true
					table.insert(roots, h)
				end
			end
		end
		if #roots == 0 then
			local mp = view.monsterPreview
			if mp then
				roots = MonsterEncounterHost.collectSessionMonsterIncludeRoots({
					monsterId = mp.monsterId,
					battleTargetId = mp.battleTargetId,
					battleSessionId = view.battleSessionId,
				})
			end
		end
		if #roots == 0 then
			return all
		end
		local filtered: { BasePart } = {}
		for _, p in all do
			if MonsterEncounterHost.hostContainingPartAmong(p, roots) then
				table.insert(filtered, p)
			end
		end
		if #filtered > 0 then
			return filtered
		end
		return all
	end

	local function monsterRayHitUnderMouse(screenPos: any): (string?, BasePart?)
		local cam = Workspace.CurrentCamera
		if not cam then
			return nil, nil
		end
		local mouse = toScreenPos(screenPos)
		local origin, direction = blendedPickRayOriginDir(cam, mouse)
		local maxDist = Config.DRAG_RAY_LENGTH
		local view = store.getBattleView()
		local roots: { Instance } = {}
		local seenRoots: { [Instance]: boolean } = {}
		for _, e in view.enemies do
			local r = MonsterEncounterHost.collectSessionMonsterIncludeRoots({
				monsterId = e.monsterId,
				battleTargetId = e.battleTargetId,
				battleSessionId = view.battleSessionId,
			})
			for _, h in r do
				if not seenRoots[h] then
					seenRoots[h] = true
					table.insert(roots, h)
				end
			end
		end
		if #roots > 0 then
			return Config.raycastSessionMonsterIncludesFirst(origin, direction, maxDist, roots)
		end
		local mp = view.monsterPreview
		if mp then
			local legacyRoots = MonsterEncounterHost.collectSessionMonsterIncludeRoots({
				monsterId = mp.monsterId,
				battleTargetId = mp.battleTargetId,
				battleSessionId = view.battleSessionId,
			})
			if #legacyRoots > 0 then
				return Config.raycastSessionMonsterIncludesFirst(origin, direction, maxDist, legacyRoots)
			end
		end
		local hitParts = sessionMonsterHitParts()
		if #hitParts == 0 then
			return nil, nil
		end
		local allow: { [BasePart]: boolean } = {}
		for _, p in hitParts do
			allow[p] = true
		end
		local paramsExclude = RaycastParams.new()
		paramsExclude.FilterType = Enum.RaycastFilterType.Exclude
		local ignore: { Instance } = {}
		local char = Players.LocalPlayer.Character
		if char then
			table.insert(ignore, char)
		end
		local smoothLocal = Workspace:FindFirstChild("_SummonVisualSmoothLocal")
		if smoothLocal then
			table.insert(ignore, smoothLocal)
		end
		paramsExclude.FilterDescendantsInstances = ignore
		return Config.raycastFirstAllowlistedMonsterPart(origin, direction, maxDist, allow, paramsExclude)
	end

	local function resolveSessionTargetFromRay(rayTargetId: string?, part: BasePart?): string?
		local view = store.getBattleView()
		if rayTargetId and rayTargetId ~= "" then
			local row = view.enemyByTargetId[rayTargetId]
			if row and row.hpCurrent > 0 then
				return rayTargetId
			end
		end
		if not part then
			return nil
		end
		local matched: { string } = {}
		for _, e in view.enemies do
			if e.hpCurrent <= 0 then
				continue
			end
			local roots = MonsterEncounterHost.collectSessionMonsterIncludeRoots({
				monsterId = e.monsterId,
				battleTargetId = e.battleTargetId,
				battleSessionId = view.battleSessionId,
			})
			if MonsterEncounterHost.hostContainingPartAmong(part, roots) then
				table.insert(matched, e.battleTargetId)
			end
		end
		if #matched == 0 then
			return nil
		end
		if #matched == 1 then
			return matched[1]
		end
		if rayTargetId then
			for _, id in matched do
				if id == rayTargetId then
					return id
				end
			end
		end
		return matched[1]
	end

	local function resolvePlayTargetFromDrag(screenPos: any): string?
		local rayResolved, part = monsterRayHitUnderMouse(screenPos)
		return resolveSessionTargetFromRay(rayResolved, part)
	end

	local battle0 = store.getBattleView()

	local battle, setBattle = React.useState(battle0)

	local dragging, setDragging = React.useState(nil :: DragPayload?)
	local dragRayDebugTarget, setDragRayDebugTarget = React.useState(nil :: string?)
	local dragRayDebugRef = React.useRef(nil :: string?)
	--- Last pierce summon pick while dragging (release-frame ray often misses; avoids falling through to `self` on Heal).
	local dragLastSummonPickRef = React.useRef(nil :: {
		summonEntityId: string,
		ownerUserId: number,
		worldCenter: Vector3?,
	}?)

	local draggingRef = React.useRef(nil :: DragPayload?)

	draggingRef.current = dragging
	local function pushDragRayDebug(nextTarget: string?)
		if dragRayDebugRef.current == nextTarget then
			return
		end
		dragRayDebugRef.current = nextTarget
		setDragRayDebugTarget(nextTarget)
	end

	local slotSlideById, setSlotSlideById = React.useState({} :: { [string]: number })
	local layoutShiftPulse, setLayoutShiftPulse = React.useState(0)
	local prevOrderRef = React.useRef({} :: { string })
	local prevIdSetRef = React.useRef({} :: { [string]: boolean })
	local switchDrawSessionIdRef = React.useRef(nil :: string?)
	local switchDrawBaselineSeqRef = React.useRef(-1 :: number)
	--- Card ids seen on the previous render; used so mid-game deals don’t replay the full-hand draw on new instances.
	local renderIdsRef = React.useRef({} :: { [string]: boolean })
	--- When `battleSessionId` changes (e.g. UI preview → real session), clear id memory so the next hand is treated as empty→full.
	local lastRenderedBattleSessionIdRef = React.useRef(nil :: string?)

	local handCards = battle.cards

	local handCount = #handCards

	local handMax = math.max(1, battle.handMax)

	local uiScale, setUiScale = React.useState(1)
	local viewportPx, setViewportPx = React.useState(Vector2.new(Config.REFERENCE_WIDTH, Config.REFERENCE_HEIGHT))
	local guiInsetPx, setGuiInsetPx = React.useState(function()
		return GuiService:GetGuiInset()
	end)
	local uiScaleLiveRef = React.useRef(uiScale)
	uiScaleLiveRef.current = uiScale

	local handTiltYPx, setHandTiltYPx = React.useBinding(0)
	local handTiltSmoothRef = React.useRef(0)
	React.useEffect(function()
		if Config.Master.HAND_TILT_VIEW_ENABLED ~= true then
			return function() end
		end
		--- Mobile / touch-first: always full hand (no cursor-based peek). `TouchEnabled` + `PreferredInput` covers most devices.
		if UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			return function() end
		end
		local conn = RunService.RenderStepped:Connect(function(dt)
			local cam = Workspace.CurrentCamera
			if not cam then
				return
			end
			local vh = cam.ViewportSize.Y
			if vh < 2 then
				return
			end
			local mouse = UserInputService:GetMouseLocation()
			local distFromBottom = math.clamp(vh - mouse.Y, 0, vh)
			local lo = vh * Config.Master.HAND_TILT_FULL_SHOW_BELOW_VP_FRAC
			local hi = math.max(lo + 1e-3, vh * Config.Master.HAND_TILT_FULL_PEEK_ABOVE_VP_FRAC)
			local hide01 = 0
			if draggingRef.current == nil then
				if distFromBottom <= lo then
					hide01 = 0
				elseif distFromBottom >= hi then
					hide01 = 1
				else
					hide01 = (distFromBottom - lo) / (hi - lo)
				end
			end
			local targetY = hide01 * Config.Master.HAND_TILT_MAX_HIDE_PX * uiScaleLiveRef.current
			local k = math.min(1, dt * Config.Master.HAND_TILT_SMOOTH_SPEED)
			local s = handTiltSmoothRef.current + (targetY - handTiltSmoothRef.current) * k
			handTiltSmoothRef.current = s
			setHandTiltYPx(s)
		end)
		return function()
			conn:Disconnect()
			handTiltSmoothRef.current = 0
			setHandTiltYPx(0)
		end
	end, {})

	React.useEffect(function()
		local function refreshLayoutMetrics()
			local cam = Workspace.CurrentCamera
			if cam then
				setUiScale(Config.computeUniformDesignScale(cam.ViewportSize))
				setViewportPx(cam.ViewportSize)
			end
			setGuiInsetPx(GuiService:GetGuiInset())
		end

		local viewportJanitor = Janitor.new()
		local function hookCamera(cam: Camera?)
			viewportJanitor:Cleanup()
			if cam then
				viewportJanitor:Add(cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshLayoutMetrics), "Disconnect")
			end
		end

		local rootJanitor = Janitor.new()
		rootJanitor:Add(
			Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
				hookCamera(Workspace.CurrentCamera)
				refreshLayoutMetrics()
			end),
			"Disconnect"
		)
		rootJanitor:Add(GuiService.MenuOpened:Connect(refreshLayoutMetrics), "Disconnect")
		rootJanitor:Add(GuiService.MenuClosed:Connect(refreshLayoutMetrics), "Disconnect")

		hookCamera(Workspace.CurrentCamera)
		refreshLayoutMetrics()

		return function()
			rootJanitor:Destroy()
			viewportJanitor:Destroy()
		end
	end, {})

	React.useEffect(function()
		local unsubscribe = store.subscribe(function()
			setBattle(store.getBattleView())
		end)

		return unsubscribe
	end, { store })

	local focusedSessionIdRef = React.useRef(nil :: string?)
	local cameraFocusAttemptTokenRef = React.useRef(0)
	React.useEffect(function()
		local sid = battle.battleSessionId
		if not sid or sid == "" then
			focusedSessionIdRef.current = nil
			cameraFocusAttemptTokenRef.current += 1
			return
		end
		if focusedSessionIdRef.current == sid then
			return
		end
		local hasEnemy = (battle.enemies and #battle.enemies > 0) or battle.monsterPreview ~= nil
		if not hasEnemy then
			return
		end
		cameraFocusAttemptTokenRef.current += 1
		local token = cameraFocusAttemptTokenRef.current
		local attemptsLeft = 24
		local function tryFocus()
			if token ~= cameraFocusAttemptTokenRef.current then
				return
			end
			local latest = store.getBattleView()
			if latest.battleSessionId ~= sid then
				return
			end
			if focusCameraOnAnySessionMonster(latest) then
				focusedSessionIdRef.current = sid
				return
			end
			if attemptsLeft <= 0 then
				return
			end
			attemptsLeft -= 1
			task.delay(0.1, tryFocus)
		end
		if focusCameraOnAnySessionMonster(battle) then
			focusedSessionIdRef.current = sid
		else
			task.delay(0.1, tryFocus)
		end
	end, { battle.battleSessionId, battle.seq })

	--- Drag outline: strict session monster `BasePart` only — clears on sky/world/other props (no Model adornee, no fallback “any tag”).
	React.useEffect(function()
		if not Config.MONSTER_DRAG_TARGET_HIGHLIGHT or not dragging then
			pushDragRayDebug(nil)
			return
		end

		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
		local hlFolder = ensureCardHandDragHighlightFolder()
		local staleInFolder = hlFolder:FindFirstChild("CardHandMonsterDragTarget")
		if staleInFolder then
			staleInFolder:Destroy()
		end
		local staleRoot = Workspace:FindFirstChild("CardHandMonsterDragTarget")
		if staleRoot then
			staleRoot:Destroy()
		end
		while true do
			local stale = playerGui:FindFirstChild("CardHandMonsterDragTarget", true)
			if not stale then
				break
			end
			stale:Destroy()
		end

		local highlight = Instance.new("Highlight")
		highlight.Name = "CardHandMonsterDragTarget"
		highlight.Enabled = false
		highlight.Adornee = nil
		highlight.FillTransparency = 1
		highlight.OutlineColor = Color3.fromRGB(255, 95, 95)
		highlight.OutlineTransparency = 0.25
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = hlFolder

		local janitor = Janitor.new()
		local dragHighlightDbgLastPrint = 0
		local dragHighlightDbgHintLastPrint = 0
		janitor:Add(
			RunService.RenderStepped:Connect(function()
				if not draggingRef.current then
					return
				end
				local dragPayload = draggingRef.current
				if not dragPayload then
					return
				end
				local view = store.getBattleView()
				local sessionLogId = if typeof(view.battleSessionId) == "string" then view.battleSessionId else nil
				local allowedKinds = ClientTargetSystem.parseAllowedSelectionKinds(dragPayload.targetMode)
				if allowedKinds.ally == true and not isCardDragTargetHighlightDebug() then
					local nowHint = os.clock()
					if nowHint - dragHighlightDbgHintLastPrint >= 2 then
						dragHighlightDbgHintLastPrint = nowHint
						Log:debug(
							"dragHighlightDebugHint",
							"Drag-highlight diagnostics are disabled. Set Workspace.DebugCardDragTargetHighlight=true for 8Hz hover traces.",
							if sessionLogId then { sessionId = sessionLogId } else nil
						)
					end
				end
				local sessionRoots: { Instance } = {}
				local seenRoots: { [Instance]: boolean } = {}
				for _, e in view.enemies do
					local roots = MonsterEncounterHost.collectSessionMonsterIncludeRoots({
						monsterId = e.monsterId,
						battleTargetId = e.battleTargetId,
						battleSessionId = view.battleSessionId,
					})
					for _, h in roots do
						if not seenRoots[h] then
							seenRoots[h] = true
							table.insert(sessionRoots, h)
						end
					end
				end
				local mousePos = UserInputService:GetMouseLocation()
				local didHighlight = false
				local highlightWin = "none"
				local summonMissReason = "---"
				--- When ally pierce returns a summon, never fall through to `self` (body ray) — that ray includes the character and steals the outline.
				local summonPickThisFrame: any = nil
				local healSetArg: { [string]: boolean } = {}
				local allyTargetThisFrame: any = nil
				if allowedKinds.enemy == true then
					local rawId, part = monsterRayHitUnderMouse(mousePos)
					local resolvedId = resolveSessionTargetFromRay(rawId, part)
					pushDragRayDebug(resolvedId)
					if resolvedId and view.enemyByTargetId[resolvedId] and view.enemyByTargetId[resolvedId].hpCurrent > 0 then
						BattleLastEnemyTarget.set(resolvedId)
					end
					local adornee =
						dragTargetHighlightAdornee(resolvedId or rawId, part, sessionRoots, #sessionRoots > 0)
					local hoverHost = if adornee
						then MonsterEncounterHost.hostContainingPartAmong(adornee, sessionRoots)
						else nil
					local useSpriteTint = hoverHost ~= nil and hoverHost:IsA("BasePart")
					if useSpriteTint then
						SpriteSheetHighlight.setHost(hoverHost :: BasePart)
						if highlight.Enabled then
							highlight.Enabled = false
						end
						if highlight.Adornee ~= nil then
							highlight.Adornee = nil
						end
						didHighlight = true
						highlightWin = "enemy_spriteTint"
						dragLastSummonPickRef.current = nil
					elseif adornee then
						SpriteSheetHighlight.clear()
						highlight.DepthMode = Enum.HighlightDepthMode.Occluded
						highlight.OutlineColor = Color3.fromRGB(255, 95, 95)
						highlight.OutlineTransparency = 0.25
						if highlight.Adornee ~= adornee then
							highlight.Adornee = adornee
						end
						if not highlight.Enabled then
							highlight.Enabled = true
						end
						didHighlight = true
						highlightWin = "enemy_highlight"
						dragLastSummonPickRef.current = nil
					end
				end
				if not didHighlight and allowedKinds.ally == true then
					local healSet = view.summonHealIdSet
					healSetArg = if healSet then healSet else {}
					local allyTarget, summonPick = ClientTargetSystem.resolveAllyOrFriendlySummonUnderMouse(
						mousePos,
						view,
						healSetArg,
						Config.DRAG_RAY_LENGTH,
						true
					)
					if allyTarget == nil and summonPick == nil then
						local fromTagged = AllyTaggedSummonPickClient.tryResolveAllyTaggedSummonUnderMouse(
							mousePos,
							view,
							Config.DRAG_RAY_LENGTH
						)
						if fromTagged then
							allyTarget = fromTagged :: any
						end
					end
					allyTargetThisFrame = allyTarget
					summonPickThisFrame = summonPick
					if summonPick then
						local eid = summonEntityIdForHighlightLookup((summonPick :: any).summonEntityId)
						if eid and eid ~= "" then
							dragLastSummonPickRef.current = {
								summonEntityId = eid,
								ownerUserId = summonPick.ownerUserId,
								worldCenter = summonPick.worldCenter,
							}
						end
					end
					local summonAdornee: Instance? = if summonPick
						then summonHighlightAdorneeFromPick(summonPick)
						else nil
					if summonPick and not summonAdornee then
						summonMissReason = "summon_pick_but_no_adornee(resolver_or_hitPart_nil)"
					elseif not summonPick then
						summonMissReason = "no_summon_pick(ray_miss_or_not_in_healSet_or_owner)"
					else
						summonMissReason = "summon_pick_ok"
					end
					pushDragRayDebug(
						if summonPick and summonAdornee
							then "summon_target"
							elseif summonPick then "summon_target_no_mesh"
							elseif allyTarget then "ally_target"
							else nil
					)
					if summonPick and summonAdornee then
						SpriteSheetHighlight.clear()
						highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						highlight.OutlineColor = Color3.fromRGB(120, 255, 170)
						--- Roblox Highlight has no outline thickness property; use a fully opaque stroke for ally targets.
						highlight.OutlineTransparency = 0
						highlight.Adornee = summonAdornee
						highlight.Enabled = true
						didHighlight = true
						highlightWin = "summon_smooth"
					elseif allyTarget and allyTarget.adornee then
						SpriteSheetHighlight.clear()
						highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						highlight.OutlineColor = Color3.fromRGB(120, 255, 170)
						highlight.OutlineTransparency = 0
						highlight.Adornee = allyTarget.adornee
						highlight.Enabled = true
						didHighlight = true
						highlightWin = "ally_humanoid"
						dragLastSummonPickRef.current = nil
					end
				end
				local selfRayHitsCharacter = ClientTargetSystem.isSelfHovered(mousePos, Config.DRAG_RAY_LENGTH)
				if not didHighlight and allowedKinds.self == true then
					if summonPickThisFrame == nil and selfRayHitsCharacter then
						dragLastSummonPickRef.current = nil
						pushDragRayDebug("self")
						SpriteSheetHighlight.clear()
						highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						highlight.OutlineColor = Color3.fromRGB(120, 255, 170)
						highlight.OutlineTransparency = 0
						highlight.Adornee = Players.LocalPlayer.Character
						highlight.Enabled = true
						didHighlight = true
						highlightWin = "self_character"
					end
				end
				if isCardDragTargetHighlightDebug() then
					local now = os.clock()
					if now - dragHighlightDbgLastPrint >= DRAG_HIGHLIGHT_DEBUG_INTERVAL_SEC then
						dragHighlightDbgLastPrint = now
						local healN = summonHealSetKeyCount(healSetArg)
						local sp = summonPickThisFrame
						local spEid = if sp then tostring((sp :: any).summonEntityId) else "nil"
						local spHit = if sp and (sp :: any).hitPart
							then ((sp :: any).hitPart :: BasePart).Name
							else "nil"
						local adW = summonPickThisFrame and summonHighlightAdorneeFromPick(summonPickThisFrame :: any)
						local adWn = if adW then adW:GetFullName() else "nil"
						local selfBlocked = summonPickThisFrame ~= nil
						local finalAd = if highlight.Adornee then highlight.Adornee:GetFullName() else "nil"
						local allyAd = if allyTargetThisFrame and (allyTargetThisFrame :: any).adornee
							then ((allyTargetThisFrame :: any).adornee :: Instance):GetFullName()
							else "nil"
						local smReason = if allowedKinds.ally == true
							then summonMissReason
							else "ally_mode_off_resolve_skipped"
						-- Use `debug` (not `trace`): default Studio threshold is DEBUG — TRACE is filtered out.
						Log:debug(
							"dragHighlightFrame",
							"Evaluated drag-highlight frame",
							{
								sessionId = sessionLogId,
								highlightWin = highlightWin,
								highlightEnabled = highlight.Enabled,
								targetMode = dragPayload.targetMode,
								allowEnemy = allowedKinds.enemy == true,
								allowAlly = allowedKinds.ally == true,
								allowSelf = allowedKinds.self == true,
								healKeyCount = healN,
								summonPickEntityId = spEid,
								summonPickHitPart = spHit,
								adorneeResolved = adWn,
								summonMissReason = smReason,
								allyAdornee = allyAd,
								selfRayHitsCharacter = selfRayHitsCharacter,
								selfBlockedBySummonPick = selfBlocked,
								finalAdornee = finalAd,
							}
						)
					end
				end
				if not didHighlight then
					pushDragRayDebug(nil)
					SpriteSheetHighlight.clear()
					highlight.DepthMode = Enum.HighlightDepthMode.Occluded
					highlight.OutlineTransparency = 0.25
					if highlight.Enabled then
						highlight.Enabled = false
					end
					if highlight.Adornee ~= nil then
						highlight.Adornee = nil
					end
				end
			end),
			"Disconnect"
		)
		janitor:Add(highlight, "Destroy")

		return function()
			pushDragRayDebug(nil)
			dragLastSummonPickRef.current = nil
			SpriteSheetHighlight.clear()
			janitor:Destroy()
		end
	end, { dragging })

	--- Player HP reached 0: end battle UI (server rejects further plays).
	local defeatHandledRef = React.useRef(false)
	React.useEffect(function()
		if battle.playerHpCurrent > 0 or not battle.monsterPreview then
			defeatHandledRef.current = false
			return
		end
		if defeatHandledRef.current then
			return
		end
		defeatHandledRef.current = true
		task.defer(function()
			local sid = store.getBattleView().battleSessionId
			if typeof(sid) ~= "string" or string.sub(sid, 1, 3) ~= "bs_" then
				return
			end
			local clientBootstrap = script.Parent.Parent.Parent:WaitForChild("bootstrap")
			local cardHand = require(clientBootstrap:WaitForChild("CardHand"))
			if cardHand.exitBattleRetainPartyHud then
				cardHand.exitBattleRetainPartyHud()
			else
				cardHand.stop()
			end
		end)
	end, { battle.playerHpCurrent, battle.monsterPreview })

	React.useEffect(function()
		local spellMap: { [Enum.KeyCode]: string } = {
			[Enum.KeyCode.One] = "spell_claw_strike",
			[Enum.KeyCode.Two] = "spell_frost_bite",
			[Enum.KeyCode.Three] = "spell_ward_chant",
		}
		local conn = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			local spellId = spellMap[input.KeyCode]
			if not spellId then
				return
			end
			if not store.getBattleView().monsterPreview then
				return
			end
			local r = ReplicatedStorage:FindFirstChild("BattleCastSpell")
			if r and r:IsA("RemoteEvent") then
				(r :: RemoteEvent):FireServer(HttpService:GenerateGUID(false), spellId)
			end
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	React.useEffect(function()
		if #battle.cards == 0 then
			prevOrderRef.current = {}
			prevIdSetRef.current = {}
			setSlotSlideById({})
			return
		end

		local currList: { string } = {}
		local set: { [string]: boolean } = {}
		for _, c in battle.cards do
			table.insert(currList, c.id)
			set[c.id] = true
		end

		local prev = prevOrderRef.current
		local pitch = Config.CELL_WIDTH + Config.CELL_PADDING_X

		if #prev == 0 then
			prevOrderRef.current = currList
			prevIdSetRef.current = set
			return
		end

		local prevSetForNew = prevIdSetRef.current

		local slides: { [string]: number } = {}
		for newIdx, id in ipairs(currList) do
			local oldIdx: number? = nil
			for i, p in ipairs(prev) do
				if p == id then
					oldIdx = i
					break
				end
			end
			if oldIdx and oldIdx > newIdx then
				slides[id] = (oldIdx - newIdx) * pitch
			end
		end

		prevOrderRef.current = currList

		if next(slides) ~= nil then
			setSlotSlideById(slides)
			setLayoutShiftPulse(function(p)
				return p + 1
			end)
			task.delay(0.4, function()
				setSlotSlideById({})
			end)
		end

		local newIds: { string } = {}
		for _, id in ipairs(currList) do
			if not prevSetForNew[id] then
				table.insert(newIds, id)
			end
		end
		prevIdSetRef.current = set

		local sidNow = battle.battleSessionId
		if typeof(sidNow) ~= "string" or sidNow == "" then
			switchDrawSessionIdRef.current = nil
			switchDrawBaselineSeqRef.current = -1
		else
			if sidNow ~= switchDrawSessionIdRef.current then
				switchDrawSessionIdRef.current = sidNow
				switchDrawBaselineSeqRef.current = battle.summonSwitchSeq
			end
		end
		local baselineSs = switchDrawBaselineSeqRef.current
		local switchRedrawCorrelated = #newIds > 0 and typeof(sidNow) == "string" and battle.summonSwitchSeq > baselineSs

		if #newIds > 0 then
			local seqSnap = battle.summonSwitchSeq
			task.delay(Config.SHIFT_THEN_DRAW_GAP_SECONDS, function()
				if switchRedrawCorrelated then
					local bail = os.clock() + 2.6
					while SummonSwitchOrbVfx.remainingHandQuietSeconds() > 0 and os.clock() < bail do
						task.wait(0.03)
					end
				end
				for _, id in newIds do
					store.bumpSoloIntroFor(id)
				end
				if typeof(sidNow) == "string" and sidNow ~= "" then
					switchDrawBaselineSeqRef.current = seqSnap
				end
			end)
		elseif typeof(sidNow) == "string" and sidNow ~= "" then
			switchDrawBaselineSeqRef.current = battle.summonSwitchSeq
		end
	end, { battle.seq, battle.cards, battle.battleSessionId, battle.summonSwitchSeq })

	React.useEffect(function()
		if not dragging then
			return
		end

		local janitor = Janitor.new()
		local function resolveRelease(screenPos: Vector2)
			local payload = draggingRef.current
			if not payload then
				return
			end

			local battle = store.getBattleView()
			local sessionId = if typeof(battle.battleSessionId) == "string" then battle.battleSessionId else nil
			local allowedKinds = ClientTargetSystem.parseAllowedSelectionKinds(payload.targetMode)
			local playTargetPayload: { [string]: any }? = nil
			if allowedKinds.enemy == true then
				local targetId = resolvePlayTargetFromDrag(screenPos)
				if not targetId then
					-- Release-frame ray can miss by a few pixels. Reuse the last valid drag hover target.
					local fallbackTarget = dragRayDebugRef.current
					if fallbackTarget and battle.enemyByTargetId[fallbackTarget] then
						targetId = fallbackTarget
					end
				end
				if targetId then
					BattleLastEnemyTarget.set(targetId)
					playTargetPayload = {
						selectionKind = "enemy",
						enemyTargetId = targetId,
					}
				end
			end
			if not playTargetPayload and allowedKinds.ally == true then
				local healSet = battle.summonHealIdSet
				local healSetArg: { [string]: boolean } = if healSet then healSet else {}
				local allyTarget, summonPick = ClientTargetSystem.resolveAllyOrFriendlySummonUnderMouse(
					screenPos,
					battle,
					healSetArg,
					Config.DRAG_RAY_LENGTH,
					true
				)
				if allyTarget == nil and summonPick == nil then
					local fromTagged = AllyTaggedSummonPickClient.tryResolveAllyTaggedSummonUnderMouse(
						screenPos,
						battle,
						Config.DRAG_RAY_LENGTH
					)
					if fromTagged then
						allyTarget = fromTagged :: any
					end
				end
				if summonPick then
					playTargetPayload = {
						selectionKind = "ally",
						summonEntityId = summonPick.summonEntityId,
						allyUserId = summonPick.ownerUserId,
						allyWorldCenter = summonPick.worldCenter,
						allyIsHumanoid = false,
					}
				elseif allyTarget then
					local allyPl: { [string]: any } = {
						selectionKind = "ally",
						allyUserId = allyTarget.allyUserId,
						allyWorldCenter = allyTarget.worldCenter,
						allyIsHumanoid = allyTarget.isHumanoid,
					}
					local sumId = (allyTarget :: any).summonEntityId
					if typeof(sumId) == "string" and sumId ~= "" then
						allyPl.summonEntityId = sumId
					end
					playTargetPayload = allyPl
				end
				if not playTargetPayload then
					local fb = dragLastSummonPickRef.current
					if fb then
						playTargetPayload = {
							selectionKind = "ally",
							summonEntityId = fb.summonEntityId,
							allyUserId = fb.ownerUserId,
							allyWorldCenter = fb.worldCenter,
							allyIsHumanoid = false,
						}
					end
				end
			end
			if not playTargetPayload and allowedKinds.self == true then
				playTargetPayload = {
					selectionKind = "self",
					allyUserId = Players.LocalPlayer.UserId,
				}
			end
			if not playTargetPayload and allowedKinds.free == true then
				local cam = Workspace.CurrentCamera
				if cam then
					local origin, direction = blendedPickRayOriginDir(cam, screenPos)
					playTargetPayload = {
						selectionKind = "free",
						freeOrigin = origin,
						freeDirection = direction,
					}
				end
			end
			if playTargetPayload then
				local requestId = HttpService:GenerateGUID(false)
				Log:debug("playCardClientAnimPlaceholder", "Client-side destroy animation placeholder", {
					sessionId = sessionId,
					requestId = requestId,
					cardLabel = payload.label,
				})
				Log:info("playCardRequest", "Sending BattlePlayCard request", {
					sessionId = sessionId,
					requestId = requestId,
					cardLabel = payload.label,
					selectionKind = playTargetPayload.selectionKind,
				})

				local play = ReplicatedStorage:FindFirstChild("BattlePlayCard")
				if play and play:IsA("RemoteEvent") then
					(play :: RemoteEvent):FireServer(requestId, payload.cardId, playTargetPayload)
				else
					Log:warn("playCardRemoteMissing", "BattlePlayCard remote is missing", {
						sessionId = sessionId,
						requestId = requestId,
					})
				end
			else
				Log:debug("playCardDragCancelled", "Drag released without a valid target", {
					sessionId = sessionId,
					cardInstanceId = payload.cardId,
					cardLabel = payload.label,
				})
			end

			dragLastSummonPickRef.current = nil
			setDragging(nil)
		end

		janitor:Add(

			UserInputService.InputEnded:Connect(function(input)
				local payload = draggingRef.current
				if not payload then
					return
				end
				if payload.inputType ~= Enum.UserInputType.MouseButton1 then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
					return
				end
				--- Same source as hover/debug: `InputEnded.Position` can differ slightly from the last pick ray.
				resolveRelease(UserInputService:GetMouseLocation())
			end),

			"Disconnect"
		)
		janitor:Add(
			UserInputService.TouchEnded:Connect(function(touchInput: any)
				local payload = draggingRef.current
				if not payload then
					return
				end
				if payload.inputType ~= Enum.UserInputType.Touch then
					return
				end
				resolveRelease(toScreenPos(touchInput))
			end),
			"Disconnect"
		)

		return function()
			janitor:Destroy()
		end
	end, { dragging })

	local function onBeginDrag(index: number, cardId: string, label: string, inputType: Enum.UserInputType)
		local cardTargetMode: string? = nil
		for _, entry in handCards do
			if entry.id == cardId then
				cardTargetMode = entry.targetMode
				break
			end
		end

		dragLastSummonPickRef.current = nil

		setDragging({

			index = index,

			cardId = cardId,

			label = label,

			targetMode = cardTargetMode,

			inputType = inputType,
		})
	end

	local draggingSlot = if dragging then dragging.index else 0

	local deckBatchEpoch = battle.drawWaveEpoch
	local soloIntroMap = battle.cardSoloIntroSerial
	local summonRosterActive = #battle.summons > 0 or #battle.rosterSummonDefIds > 0

	local sessionId = battle.battleSessionId
	if lastRenderedBattleSessionIdRef.current ~= sessionId then
		lastRenderedBattleSessionIdRef.current = sessionId
		renderIdsRef.current = {}
	end

	local prevRenderIds = renderIdsRef.current
	local emptyToFull = handCount > 0 and not next(prevRenderIds)
	local nextRenderIds: { [string]: boolean } = {}

	local gridChildren: { [string]: any } = {

		Layout = React.createElement("UIGridLayout", {

			FillDirection = Enum.FillDirection.Horizontal,

			HorizontalAlignment = Enum.HorizontalAlignment.Center,

			VerticalAlignment = Enum.VerticalAlignment.Bottom,

			SortOrder = Enum.SortOrder.LayoutOrder,

			CellSize = UDim2.fromOffset(Config.CELL_WIDTH, Config.CELL_HEIGHT),

			CellPadding = UDim2.fromOffset(Config.CELL_PADDING_X, Config.CELL_PADDING_Y),
		}),
	}

	for i = 1, #handCards do
		local entry = handCards[i]

		local summonPoolMuted = entry.sourceGeneratorId == "pool_pet" and not summonRosterActive
		local affordable = battle.energyCurrent >= entry.cost and not summonPoolMuted
		local isNewId = prevRenderIds[entry.id] ~= true
		local skipDeckBatchOnMount = isNewId and not emptyToFull
		nextRenderIds[entry.id] = true

		gridChildren["Card" .. i] = React.createElement(HandCard, {

			key = entry.id,

			index = i,

			cardId = entry.id,

			label = entry.label,

			energyCost = entry.cost,

			isPlayerPoolCard = entry.sourceGeneratorId == "pool_character",

			summonPoolMuted = summonPoolMuted,

			affordable = affordable,

			handSize = handMax,

			deckBatchEpoch = deckBatchEpoch,

			skipDeckBatchOnMount = skipDeckBatchOnMount,

			soloIntroSerial = soloIntroMap[entry.id] or 0,

			slotSlideFromPx = slotSlideById[entry.id] or 0,

			layoutShiftPulse = layoutShiftPulse,

			drawSpacingSeconds = Config.DRAW_SPACING_SECONDS,

			draggingSlotIndex = draggingSlot,
			onBeginDrag = onBeginDrag,
		})
	end

	if handCount == 0 then
		renderIdsRef.current = {}
	else
		renderIdsRef.current = nextRenderIds
	end

	local handGrid = React.createElement("Frame", {

		Size = UDim2.fromScale(1, 1),

		BackgroundTransparency = 1,

		ZIndex = 1,
	}, gridChildren)

	--- Chrome must be full-screen; `HudZone_BottomStripe` is only ~HUD_ROW_HEIGHT tall and bottom-anchored.
	--- Nesting chrome under that stripe made top-left HUD coordinates relative to the bottom band (wrong).
	local sessionActive =
		typeof(battle.battleSessionId) == "string" and battle.battleSessionId ~= ""

	local scaleForInset = math.max(uiScale, 1e-4)
	local canvasDesignSize = Vector2.new(viewportPx.X / scaleForInset, viewportPx.Y / scaleForInset)
	local mainPartyInsetDesignPx = Vector2.zero
	if Config.Master.APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY == true then
		mainPartyInsetDesignPx =
			Vector2.new(guiInsetPx.X / scaleForInset, guiInsetPx.Y / scaleForInset)
	end

	local chromeLayer = React.createElement(HandChrome, {
		energyCurrent = battle.energyCurrent,
		energyMax = battle.energyMax,
		nextEnergyServerTime = battle.nextEnergyServerTime,
		regenPeriod = battle.regenPeriod,
		playsCurrent = Config.MOCK_PLAYS_CURRENT,
		playsMax = Config.MOCK_PLAYS_MAX,
		handCount = handCount,
		handMax = handMax,
		playerHpCurrent = battle.playerHpCurrent,
		playerHpMax = battle.playerHpMax,
		wheels = battle.wheels,
		monsterPreview = battle.monsterPreview,
		rewardPreview = battle.rewardPreview,
		spellCooldowns = battle.spellCooldowns,
		reinforcementCount = math.max(0, #battle.enemies - 1),
		summons = battle.summons,
		rosterSummonDefIds = battle.rosterSummonDefIds,
		activeSummonEntityId = battle.activeSummonEntityId,
		worldPartyHud = not sessionActive,
		mainPartyInsetDesignPx = mainPartyInsetDesignPx,
	})

	local bottomChildren: { [string]: any } = {
		HandCenter = React.createElement("Frame", {

			Name = "HudZone_PlayerHandBar",

			AnchorPoint = Vector2.new(0.5, 1),

			Position = handTiltYPx:map(function(y: number): UDim2
				return UDim2.new(0.5, 0, 1, y)
			end),

			Size = UDim2.fromOffset(handBarWidthFor(handMax), Config.HAND_BAR_HEIGHT),

			BackgroundTransparency = 1,

			ZIndex = 3,

			Active = true,
		}, {
			HandRow = handGrid,
		}),
	}

	return React.createElement("Frame", {

		Name = "BattleHudRoot",

		Size = UDim2.new(1, 0, 1, 0),

		BackgroundTransparency = 1,

		Active = false,
	}, {
		RootDesignScale = React.createElement("UIScale", {
			Scale = uiScale,
		}),
		HudBattleDesignCanvas = React.createElement("Frame", {
			Name = "HudBattleDesignCanvas",
			Size = UDim2.fromOffset(canvasDesignSize.X, canvasDesignSize.Y),
			Position = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			ClipsDescendants = false,
		}, {
			ChromeLayer = chromeLayer,

			BottomStripe = React.createElement("Frame", {

				Name = "HudZone_BottomStripe",

				Visible = sessionActive,

				AnchorPoint = Vector2.new(0.5, 1),

				Position = UDim2.new(0.5, 0, 1, -Config.HAND_BOTTOM_MARGIN),

				Size = UDim2.new(1, -Config.HUD_SCREEN_PAD_X * 2, 0, Config.HUD_ROW_HEIGHT),

				BackgroundTransparency = 1,

				Active = false,

				ZIndex = 10,
			}, bottomChildren),

			DragRayDebug = if sessionActive and dragging
				then React.createElement("TextLabel", {
					Name = "DragRayDebug",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 18),
					Size = UDim2.fromOffset(320, 28),
					BackgroundColor3 = Color3.fromRGB(15, 18, 24),
					BackgroundTransparency = 0.2,
					TextColor3 = Color3.fromRGB(230, 240, 255),
					TextStrokeTransparency = 0.65,
					TextSize = 15,
					Font = Enum.Font.GothamMedium,
					Text = "Drag target: " .. (dragRayDebugTarget or "none"),
					ZIndex = 20,
				})
				else nil,
		}),
	})
end

return HandApp
