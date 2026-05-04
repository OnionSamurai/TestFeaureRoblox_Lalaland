local TweenService = game:GetService("TweenService")

--- After `escapeAt` fires: **squash → pop w/ overshoot → slam** (~0.35s total), then destroy host.
local escape_burst_monster = {}

local TOTAL_SEC = 0.35
local SQUASH_SEC = 0.07
local POP_SEC = 0.14
local DROP_SEC = TOTAL_SEC - SQUASH_SEC - POP_SEC --- 0.14

local SQUASH_Y_MUL = 0.5
local SQUASH_XZ_MUL = 1.12
local POP_UP_STUDS = 2.65
local DROP_BELOW_STUDS = 6.5

function escape_burst_monster.start(ctx: any)
	local host = ctx.host
	if not host or not host.Parent then
		return
	end
	if ctx.escapeBurstActive == true then
		return
	end

	ctx.escapeBurstActive = true
	ctx.pendingDestroy = true
	ctx.escapeAt = nil
	host:SetAttribute("MonsterEscapeSink", true)

	host.Anchored = true
	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = false

	local startCF = host.CFrame
	local baseSize = host.Size

	local bb = host:FindFirstChild("MonsterSpriteGui", true)
	local img = if bb then bb:FindFirstChild("Sprite") else nil

	local function destroyHost()
		if host.Parent then
			host:Destroy()
		end
	end

	--- 1) Squash load (anticipation)
	local squashGoals = {
		Size = Vector3.new(baseSize.X * SQUASH_XZ_MUL, baseSize.Y * SQUASH_Y_MUL, baseSize.Z * SQUASH_XZ_MUL),
		CFrame = startCF * CFrame.new(0, -0.28, 0),
	}
	local squashTween = TweenService:Create(
		host,
		TweenInfo.new(SQUASH_SEC, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		squashGoals
	)

	squashTween.Completed:Once(function()
		if not host.Parent then
			return
		end
		--- 2) Stretch + pop with **Back Out** overshoot past apex
		local apexCF = startCF * CFrame.new(0, POP_UP_STUDS, 0)
		local popGoals = {
			Size = baseSize,
			CFrame = apexCF,
		}
		local popTween = TweenService:Create(
			host,
			TweenInfo.new(POP_SEC, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			popGoals
		)

		popTween.Completed:Once(function()
			if not host.Parent then
				return
			end
			--- 3) Slam: flat squash + drive down + fade
			local slamCF = startCF * CFrame.new(0, -DROP_BELOW_STUDS, 0)
			local flatY = math.max(2.8, baseSize.Y * 0.22)
			local slamGoals = {
				CFrame = slamCF,
				Size = Vector3.new(baseSize.X * 1.22, flatY, baseSize.Z * 1.22),
				Transparency = 1,
			}
			local slamTween = TweenService:Create(
				host,
				TweenInfo.new(DROP_SEC, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
				slamGoals
			)

			if img and img:IsA("ImageLabel") then
				local imgTween = TweenService:Create(
					img,
					TweenInfo.new(DROP_SEC, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
					{ ImageTransparency = 1 }
				)
				imgTween:Play()
			end

			slamTween.Completed:Once(destroyHost)
			slamTween:Play()
		end)

		popTween:Play()
	end)

	squashTween:Play()
end

return escape_burst_monster
