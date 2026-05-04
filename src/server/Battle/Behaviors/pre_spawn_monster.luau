local TweenService = game:GetService("TweenService")

local FanPortalWander = require(script.Parent:WaitForChild("FanPortalWander"))

local pre_spawn_monster = {}

local PRE_SPAWN_RISE_STUDS = 10
--- Buried → final height (cartoony ease-out).
local RISE_DURATION_SEC = 0.4
local RISE_EASING = Enum.EasingStyle.Quint
local RISE_DIRECTION = Enum.EasingDirection.Out
--- At arrival: small pop up, then settle down.
local OVERSHOOT_UP_STUDS = 0.55
local OVERSHOOT_DURATION_SEC = 0.12
local OVERSHOOT_EASING = Enum.EasingStyle.Back
local OVERSHOOT_DIRECTION = Enum.EasingDirection.Out
local SETTLE_DURATION_SEC = 0.14
local SETTLE_EASING = Enum.EasingStyle.Quad
local SETTLE_DIRECTION = Enum.EasingDirection.In

local function buriedCFrame(finalPos: Vector3): CFrame
	return CFrame.new(finalPos - Vector3.new(0, PRE_SPAWN_RISE_STUDS, 0))
end

local function setSpriteBillboardEnabled(host: BasePart, enabled: boolean)
	local bb = host:FindFirstChild("MonsterSpriteGui", true)
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = enabled
	end
end

function pre_spawn_monster.start(ctx: any, finalPos: Vector3, staggerDelaySec: number?)
	local host = ctx.host
	if not host or not host:IsDescendantOf(workspace) then
		return
	end

	local delay = if typeof(staggerDelaySec) == "number" and staggerDelaySec > 0 then staggerDelaySec else 0
	ctx.preSpawnSeq = (ctx.preSpawnSeq or 0) + 1
	local seq = ctx.preSpawnSeq

	ctx.preSpawnComplete = false
	host:SetAttribute("MonsterSpawnState", "pre_spawn")
	host:SetAttribute("MonsterPreSpawnComplete", false)
	host.CanCollide = false

	host.CFrame = buriedCFrame(finalPos)
	if delay > 0 then
		setSpriteBillboardEnabled(host, false)
	end

	local function finishSpawn()
		if seq ~= ctx.preSpawnSeq or not host.Parent then
			return
		end
		ctx.preSpawnComplete = true
		host:SetAttribute("MonsterSpawnState", "spawned")
		host:SetAttribute("MonsterPreSpawnComplete", true)
		host.CanCollide = true
		host.Anchored = true
		FanPortalWander.resumeAfterWorldSession(ctx)
	end

	local function playSettle()
		if seq ~= ctx.preSpawnSeq or not host.Parent then
			return
		end
		local settleTween = TweenService:Create(
			host,
			TweenInfo.new(SETTLE_DURATION_SEC, SETTLE_EASING, SETTLE_DIRECTION),
			{ CFrame = CFrame.new(finalPos) }
		)
		ctx.janitor:Add(settleTween, "Cancel", "preSpawnTween")
		settleTween.Completed:Once(finishSpawn)
		settleTween:Play()
	end

	local function playOvershoot()
		if seq ~= ctx.preSpawnSeq or not host.Parent then
			return
		end
		local upPos = finalPos + Vector3.new(0, OVERSHOOT_UP_STUDS, 0)
		local popTween = TweenService:Create(
			host,
			TweenInfo.new(OVERSHOOT_DURATION_SEC, OVERSHOOT_EASING, OVERSHOOT_DIRECTION),
			{ CFrame = CFrame.new(upPos) }
		)
		ctx.janitor:Add(popTween, "Cancel", "preSpawnTween")
		popTween.Completed:Once(playSettle)
		popTween:Play()
	end

	local function beginSequence()
		if seq ~= ctx.preSpawnSeq or not host.Parent then
			return
		end
		setSpriteBillboardEnabled(host, true)

		local riseTween = TweenService:Create(
			host,
			TweenInfo.new(RISE_DURATION_SEC, RISE_EASING, RISE_DIRECTION),
			{ CFrame = CFrame.new(finalPos) }
		)
		ctx.janitor:Add(riseTween, "Cancel", "preSpawnTween")
		riseTween.Completed:Once(playOvershoot)
		riseTween:Play()
	end

	if delay > 0 then
		task.delay(delay, beginSequence)
	else
		beginSequence()
	end
end

return pre_spawn_monster
