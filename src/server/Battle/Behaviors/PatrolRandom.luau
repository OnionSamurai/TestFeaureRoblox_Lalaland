local TweenService = game:GetService("TweenService")

local PatrolRandom = {}

function PatrolRandom.start(ctx: any)
	ctx.nextPatrolAt = 0
end

function PatrolRandom.cancelPatrolTween(ctx: any)
	ctx.janitor:Remove("patrolTween")
end

--- After battle / escape countdown, allow the next patrol tick immediately (avoids freeze while nextPatrolAt stayed in the future during inSession).
function PatrolRandom.resumeAfterWorldSession(ctx: any)
	PatrolRandom.cancelPatrolTween(ctx)
	ctx.nextPatrolAt = 0
end

local function randomOffset(rng: Random, radius: number): Vector3
	local theta = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(radius * 0.25, radius)
	return Vector3.new(math.cos(theta) * dist, 0, math.sin(theta) * dist)
end

function PatrolRandom.update(ctx: any, now: number)
	if ctx.preSpawnComplete ~= true then
		return
	end
	if ctx.inSession then
		return
	end
	local host = ctx.host
	if not host or not host:IsDescendantOf(workspace) then
		return
	end
	local escapeAt = ctx.escapeAt
	if typeof(escapeAt) == "number" and now >= escapeAt then
		return
	end
	if now < (ctx.nextPatrolAt or 0) then
		return
	end
	-- Post-battle escape window: wander more often and a bit farther until escapeAt, then occupancy destroys the host.
	local isEscaping = typeof(escapeAt) == "number" and now < escapeAt
	local remaining = if isEscaping then (escapeAt :: number) - now else nil
	local wanderRadius = if isEscaping then ctx.patrolRadius * 1.2 else ctx.patrolRadius
	local tweenLo, tweenHi = 1.2, 2.2
	local waitLo, waitHi = 2.1, 3.4
	if isEscaping then
		tweenLo, tweenHi = 0.85, 1.45
		waitLo, waitHi = 1.2, 2.0
	end
	local tweenDur = ctx.rng:NextNumber(tweenLo, tweenHi)
	if remaining and remaining < tweenDur then
		tweenDur = math.clamp(remaining * 0.55, 0.35, tweenDur)
	end
	-- Wander from **current** position so we never tween back into a bad initial spawn (e.g. totem overlap).
	local origin = host.Position
	local delta = randomOffset(ctx.rng, wanderRadius)
	local goalPos = origin + delta
	local goalCF = CFrame.new(goalPos) * CFrame.Angles(0, ctx.rng:NextNumber(0, math.pi * 2), 0)
	local t = TweenService:Create(host, TweenInfo.new(tweenDur, Enum.EasingStyle.Sine), { CFrame = goalCF })
	t:Play()
	ctx.janitor:Add(t, "Cancel", "patrolTween")
	ctx.nextPatrolAt = now + ctx.rng:NextNumber(waitLo, waitHi)
end

return PatrolRandom
