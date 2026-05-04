--[[
	Battle session hooks applied across all totem records (target id → runtime mutation).
]]

local FanPortalWander = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("FanPortalWander"))
local TotemLogic = require(script.Parent:WaitForChild("TotemLogic"))
local TotemRegistry = require(script.Parent:WaitForChild("TotemRegistry"))
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MonsterAnimationService = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("MonsterAnimationService"))

local TotemBattleMutator = {}
local DEATH_FRAME_INDEX = 9
local DEATH_HOLD_SEC = 4.22
local DESPAWN_TWEEN_SEC = 2.42
local DESPAWN_DRIFT_Y = -6.8

local deathAnimatingHostSet: { [Instance]: boolean } = {}

local function cancelHostMoveTween(rt: any)
	rt.janitor:Remove("patrolTween")
end

local function decodeSpriteSheet(host: BasePart): MonsterAnimationService.MonsterSpriteSheetConfig?
	local raw = host:GetAttribute("SpriteSheetJson")
	if typeof(raw) ~= "string" or raw == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then
		return nil
	end
	local valid = MonsterAnimationService.validate(decoded :: any)
	if not valid then
		return nil
	end
	return decoded :: any
end

local function applyDeadFrame(host: BasePart)
	host:SetAttribute("SpriteForceFrame", DEATH_FRAME_INDEX)
	local bb = host:FindFirstChild("MonsterSpriteGui", true)
	if not bb or not bb:IsA("BillboardGui") then
		return
	end
	local img = bb:FindFirstChild("Sprite")
	if not img or not img:IsA("ImageLabel") then
		return
	end
	local sheet = decodeSpriteSheet(host)
	if not sheet then
		return
	end
	local total = sheet.gridColumns * sheet.gridRows
	if DEATH_FRAME_INDEX >= 1 and DEATH_FRAME_INDEX <= total then
		MonsterAnimationService.applyFrameToImageLabel(img, sheet, DEATH_FRAME_INDEX)
	end
end

local function runDeathDespawn(host: BasePart)
	if not host.Parent or deathAnimatingHostSet[host] then
		return
	end
	deathAnimatingHostSet[host] = true

	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = false
	host.Anchored = true
	applyDeadFrame(host)

	task.delay(DEATH_HOLD_SEC, function()
		if not host.Parent then
			deathAnimatingHostSet[host] = nil
			return
		end
		local goalsPart = {
			CFrame = host.CFrame + Vector3.new(0, DESPAWN_DRIFT_Y, 0),
			Transparency = 1,
		}
		local tweenInfo = TweenInfo.new(DESPAWN_TWEEN_SEC, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local partTween = TweenService:Create(host, tweenInfo, goalsPart)

		local bb = host:FindFirstChild("MonsterSpriteGui", true)
		local img = if bb then bb:FindFirstChild("Sprite") else nil
		local imgTween = nil
		if img and img:IsA("ImageLabel") then
			imgTween = TweenService:Create(img, tweenInfo, { ImageTransparency = 1 })
			imgTween:Play()
		end

		partTween:Play()
		partTween.Completed:Once(function()
			deathAnimatingHostSet[host] = nil
			if host.Parent then
				host:Destroy()
			end
		end)
	end)
end

--- After a world session ends: patrol / portal wander should orbit **here**, not snap back to the old totem ring.
local function syncPatrolAnchorToHostNow(rt: any)
	local host = rt.host
	if not host or not host:IsA("BasePart") then
		return
	end
	local p = host.Position
	rt.slotAnchorWorld = p
	host:SetAttribute("MonsterSlotFinalPos", p)
end

local function forEachMatchingRuntime(targetSet: { [string]: boolean }, fn: (any) -> ())
	for _, rec in TotemRegistry.getAllRecords() do
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if targetSet[rt.battleTargetId] then
					fn(rt)
				end
			end
		end
	end
end

function TotemBattleMutator.markTargetsInSession(targetIds: { string }, sessionId: string)
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	forEachMatchingRuntime(set, function(rt: any)
		rt.inSession = true
		rt.escapeAt = nil
		rt.host:SetAttribute("BattleSessionId", sessionId)
		cancelHostMoveTween(rt)
		rt:syncWorldAppearance()
	end)
end

function TotemBattleMutator.clearTargetsSession(targetIds: { string }, sessionId: string)
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	forEachMatchingRuntime(set, function(rt: any)
		if rt.pendingDestroy == true then
			return
		end
		local attr = rt.host:GetAttribute("BattleSessionId")
		if typeof(attr) == "string" and attr ~= "" and attr ~= sessionId then
			return
		end
		local preserveEsc = typeof(rt.escapeAt) == "number" and os.clock() < rt.escapeAt
		rt.inSession = false
		rt.host:SetAttribute("BattleSessionId", nil)
		cancelHostMoveTween(rt)
		--- Always re-anchor wander to **here** (e.g. post-defeat fan) and arm portal tweens, even while `escapeAt` waits for sink.
		syncPatrolAnchorToHostNow(rt)
		FanPortalWander.resumeAfterWorldSession(rt)
		if not preserveEsc then
			rt.escapeAt = nil
		end
		rt:syncWorldAppearance()
	end)
end

--- Sets `escapeAt` for timed sink (`escape_burst_monster`). Portal wander keeps running until sink starts.
function TotemBattleMutator.markTargetsPendingEscape(targetIds: { string }, delaySec: number, sessionId: string?)
	local now = os.clock()
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	forEachMatchingRuntime(set, function(rt: any)
		if sessionId == nil or rt.host:GetAttribute("BattleSessionId") == sessionId then
			rt.inSession = false
			rt.escapeAt = now + math.max(0, delaySec)
			rt.host:SetAttribute("BattleSessionId", nil)
			cancelHostMoveTween(rt)
			syncPatrolAnchorToHostNow(rt)
			FanPortalWander.resumeAfterWorldSession(rt)
			rt:syncWorldAppearance()
		end
	end)
end

function TotemBattleMutator.destroyTargets(targetIds: { string }, sessionId: string?)
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	for _, rec in TotemRegistry.getAllRecords() do
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if set[rt.battleTargetId] then
					if sessionId == nil or rt.host:GetAttribute("BattleSessionId") == sessionId then
						rt.inSession = false
						rt.pendingDestroy = true
						cancelHostMoveTween(rt)
						rt.host:SetAttribute("BattleSessionId", nil)
						rt.host:SetAttribute("MonsterDeadPendingDestroy", true)
						CollectionService:RemoveTag(rt.host, "monster")
						if rt.host.Parent then
							runDeathDespawn(rt.host)
						end
					end
				end
			end
		end
		TotemLogic.pruneDestroyedRuntimes(rec)
	end
end

function TotemBattleMutator.getZoneIdByTargetId(targetId: string): string?
	for _, rec in TotemRegistry.getAllRecords() do
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if rt.battleTargetId == targetId then
					return rec.zoneDef.zoneId
				end
			end
		end
	end
	return nil
end

return TotemBattleMutator
