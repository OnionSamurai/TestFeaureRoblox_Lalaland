local TweenService = game:GetService("TweenService")

local escape_burst_monster = {}

local POP_UP_SEC = 0.25
local POP_UP_STUDS = 1.35
local BURST_DOWN_SEC = 0.22
local BURST_DOWN_STUDS = 9.5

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
	host:SetAttribute("MonsterEscapeBurst", true)

	host.Anchored = true
	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = false

	local upGoal = {
		CFrame = host.CFrame + Vector3.new(0, POP_UP_STUDS, 0),
	}
	local upTween = TweenService:Create(
		host,
		TweenInfo.new(POP_UP_SEC, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		upGoal
	)

	upTween.Completed:Once(function()
		if not host.Parent then
			return
		end
		local downGoal = {
			CFrame = host.CFrame + Vector3.new(0, -BURST_DOWN_STUDS, 0),
			Transparency = 1,
		}
		local downTween = TweenService:Create(
			host,
			TweenInfo.new(BURST_DOWN_SEC, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
			downGoal
		)

		local bb = host:FindFirstChild("MonsterSpriteGui", true)
		local img = if bb then bb:FindFirstChild("Sprite") else nil
		if img and img:IsA("ImageLabel") then
			local imgTween = TweenService:Create(
				img,
				TweenInfo.new(BURST_DOWN_SEC, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
				{ ImageTransparency = 1 }
			)
			imgTween:Play()
		end

		downTween.Completed:Once(function()
			if host.Parent then
				host:Destroy()
			end
		end)
		downTween:Play()
	end)

	upTween:Play()
end

return escape_burst_monster
