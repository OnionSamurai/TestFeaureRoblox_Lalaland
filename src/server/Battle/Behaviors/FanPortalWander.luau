--!strict
--[[
	Ambient **fan-slot-local** motion: small anchored tweens (5–10 studs horizontal) around
	`slotAnchorWorld` only (the pack spawn / slot ring position). Not tied to `MonsterSlotFinalPos`
	(which changes during battle engage layout). After pre-spawn, not in session. **`patrolTween`**
	janitor slot so `TotemBattleMutator.cancelHostMoveTween` clears it for engage / session.
]]

local TweenService = game:GetService("TweenService")

local PORTAL_MIN_STUDS = 5
local PORTAL_MAX_STUDS = 10
local TWEEN_LO_SEC = 1.0
local TWEEN_HI_SEC = 1.65
local WAIT_LO_SEC = 2.4
local WAIT_HI_SEC = 3.9

local FanPortalWander = {}

local function readWanderCenter(ctx: any): Vector3?
	local host = ctx.host
	if not host or not host:IsA("BasePart") then
		return nil
	end
	local sw = ctx.slotAnchorWorld
	if typeof(sw) == "Vector3" then
		return sw :: Vector3
	end
	return host.Position
end

function FanPortalWander.start(ctx: any)
	ctx.nextFanPortalAt = 0
end

function FanPortalWander.cancelTween(ctx: any)
	ctx.janitor:Remove("patrolTween")
end

function FanPortalWander.resumeAfterWorldSession(ctx: any)
	FanPortalWander.cancelTween(ctx)
	ctx.nextFanPortalAt = 0
end

local function randomXZOffset(rng: Random, dist: number): Vector3
	local theta = rng:NextNumber(0, math.pi * 2)
	return Vector3.new(math.cos(theta) * dist, 0, math.sin(theta) * dist)
end

function FanPortalWander.update(ctx: any, now: number)
	if ctx.preSpawnComplete ~= true then
		return
	end
	if ctx.inSession == true then
		return
	end
	if ctx.pendingDestroy == true then
		return
	end
	if ctx.escapeBurstActive == true then
		return
	end
	--- `escapeAt` only schedules sink despawn (`TotemLogic.releaseExpiredEscapingRuntimes`); do not freeze portal wander.
	local host = ctx.host
	if not host or not host:IsA("BasePart") or not host.Anchored then
		return
	end
	if not host:IsDescendantOf(workspace) then
		return
	end
	if now < (ctx.nextFanPortalAt or 0) then
		return
	end

	local center = readWanderCenter(ctx)
	if not center then
		return
	end

	local dist = ctx.rng:NextNumber(PORTAL_MIN_STUDS, PORTAL_MAX_STUDS)
	local flat = randomXZOffset(ctx.rng, dist)
	local goalPos = Vector3.new(center.X + flat.X, center.Y, center.Z + flat.Z)
	local yaw = ctx.rng:NextNumber(0, math.pi * 2)
	local goalCF = CFrame.new(goalPos) * CFrame.Angles(0, yaw, 0)

	local tweenDur = ctx.rng:NextNumber(TWEEN_LO_SEC, TWEEN_HI_SEC)
	local tw = TweenService:Create(host, TweenInfo.new(tweenDur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = goalCF })
	tw:Play()
	ctx.janitor:Add(tw, "Cancel", "patrolTween")
	ctx.nextFanPortalAt = now + ctx.rng:NextNumber(WAIT_LO_SEC, WAIT_HI_SEC)
end

return FanPortalWander
