--[[
	Player status cluster — inner layout from Studio scrape (`tools/studio/Temp/Temp.md`).
	Outer `Player` frame size matches `CardHandMaster.HUD_PLAYER_CLUSTER_*` (design px @ 1920×1080).

	Live logic: Base layer drain from energy fraction; Energy bar fill from regen progress;
	HP bar fill from playerHpCurrent / playerHpMax (**player only**; summon HP uses HandChrome summon strips).
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Constants = require(script.Parent:WaitForChild("Constants"))
local HpBar = require(script.Parent:WaitForChild("HpBar"))
local L = require(script.Parent:WaitForChild("layout"):WaitForChild("BattleEnergyClusterLayout"))
local Cfg = require(script.Parent:WaitForChild("config"):WaitForChild("PlayerHudConfig"))

export type ClusterProps = {
	layoutOrder: number?,
	energyCurrent: number,
	energyMax: number,
	nextEnergyServerTime: number,
	regenPeriod: number,
	playerHpCurrent: number,
	playerHpMax: number,
	--- Deprecated: explorer HUD now shows energy full between fights; keep prop for compatibility.
	hideBattleResources: boolean?,
}

local LUCKIEST = Font.new(Cfg.Text.EnergyNumber.FontFamily, Cfg.Text.EnergyNumber.FontWeight, Cfg.Text.EnergyNumber.FontStyle)
local ASSETS = Cfg.Assets
local COLORS = Cfg.Colors
local PILL_GAUGE_OVERLAY_TRANSPARENCY = Cfg.Numbers.EnergyPillOverlayTransparency

--- Bottom-fill on Base: gradient axis top→bottom (Rotation 90).
local function orbFillBottomUpTransparency(energyFrac: number): NumberSequence
	local f = math.clamp(energyFrac, 0, 1)
	local soft = 0.012
	if f <= 1e-4 then
		return NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	if f >= 1 - 1e-4 then
		return NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
	end
	local cut = 1 - f
	local a = math.clamp(cut - soft, 0, 1)
	local b = math.clamp(cut + soft, 0, 1)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(a, 1),
		NumberSequenceKeypoint.new(b, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local function pillRegenProgress01(props: ClusterProps): number
	if props.energyCurrent >= props.energyMax then
		return 0
	end
	if props.regenPeriod <= 0 or props.nextEnergyServerTime <= 0 then
		return 0
	end
	local now = Workspace:GetServerTimeNow()
	local p = 1 - math.clamp(props.nextEnergyServerTime - now, 0, props.regenPeriod) / props.regenPeriod
	return math.clamp(p, 0, 1)
end

local function digitCount(n: number): number
	local i = math.max(0, math.floor(n + 0.5))
	if i == 0 then
		return 1
	end
	return #tostring(i)
end

local function paddedHpText(currentHp: number, maxHpRaw: number): string
	local maxHp = math.max(1, math.floor(maxHpRaw + 0.5))
	local cur = math.clamp(math.floor(currentHp + 0.5), 0, maxHp)
	local w = digitCount(maxHp)
	return string.format("%" .. tostring(w) .. "d/%" .. tostring(w) .. "d", cur, maxHp)
end

local function BattleEnergyCluster(props: ClusterProps)
	local propsRef = React.useRef(props)
	propsRef.current = props

	local energyText = tostring(props.energyCurrent)
	local hpMax = math.max(props.playerHpMax, 1)
	local hpFrac = math.clamp(props.playerHpCurrent / hpMax, 0, 1)

	local maxE = math.max(props.energyMax, 1)
	local energyFrac = math.clamp(props.energyCurrent / maxE, 0, 1)
	local fillColor = if energyFrac < 0.3 then COLORS.OrbLow else COLORS.OrbNormalFill

	local gradBinding, setGrad = React.useBinding(Vector2.new(0, 0))
	React.useEffect(function()
		local t0 = os.clock()
		local conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			setGrad(Vector2.new(0, math.sin(t * 2) * 0.02))
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	local drainSeq = orbFillBottomUpTransparency(energyFrac)
	local layer1DrainGradient = {
		Rotation = 90,
		Transparency = drainSeq,
		Offset = gradBinding,
	}

	local pillRegenBinding, setPillRegen = React.useBinding(pillRegenProgress01(props))
	React.useEffect(function()
		local conn = RunService.RenderStepped:Connect(function()
			setPillRegen(pillRegenProgress01(propsRef.current))
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	React.useEffect(function()
		setPillRegen(pillRegenProgress01(props))
	end, {
		props.energyCurrent,
		props.energyMax,
		props.nextEnergyServerTime,
		props.regenPeriod,
	})

	local energyFillBinding = pillRegenBinding:map(function(p: number): UDim2
		return UDim2.new(math.clamp(p, 0, 1), 0, 1, 0)
	end)

	local hpLabelText = paddedHpText(props.playerHpCurrent, props.playerHpMax)
	local showCombatResources = props.hideBattleResources ~= true

	return React.createElement("Frame", {
		Name = "Player",
		LayoutOrder = props.layoutOrder or 0,
		BackgroundColor3 = Color3.fromRGB(170, 0, 0),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.new(0, Constants.HUD_PLAYER_CLUSTER_W, 0, Constants.HUD_PLAYER_CLUSTER_H),
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromScale(0, 0),
		ClipsDescendants = false,
	}, {
		PlayerBodyUI = React.createElement("Frame", {
			Name = "PlayerBodyUI",
			BackgroundColor3 = Color3.fromRGB(255, 169, 140),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Position = L.PlayerBodyUI.Position,
			Size = L.PlayerBodyUI.Size,
			ZIndex = 1,
			ClipsDescendants = false,
		}, {
			orb = React.createElement("Frame", {
				Name = "orb",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Visible = showCombatResources,
				Position = L.Orb.Position,
				Size = L.Orb.Size,
				ZIndex = 2,
				ClipsDescendants = false,
			}, {
				Ring = React.createElement("ImageLabel", {
					Name = "Ring",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Position = L.OrbRing.Position,
					Size = L.OrbRing.Size,
					Image = ASSETS.OrbRing,
					ImageColor3 = Color3.fromRGB(255, 255, 255),
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 2,
				}),
				Base = React.createElement("ImageLabel", {
					Name = "Base",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Position = L.OrbBase.Position,
					Size = L.OrbBase.Size,
					Image = ASSETS.OrbBase,
					ImageColor3 = fillColor,
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 2,
				}, {
					Drain = React.createElement("UIGradient", layer1DrainGradient),
				}),
				Hightlight = React.createElement("ImageLabel", {
					Name = "Hightlight",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Position = L.OrbHighlight.Position,
					Size = L.OrbHighlight.Size,
					Image = ASSETS.OrbHighlight,
					ImageColor3 = Color3.fromRGB(255, 255, 255),
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 2,
				}),
				EnergyNumber = React.createElement("TextLabel", {
					Name = "ENergy Number",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Position = L.OrbEnergyNumber.Position,
					Size = L.OrbEnergyNumber.Size,
					FontFace = LUCKIEST,
					Text = energyText,
					TextColor3 = Cfg.Text.EnergyNumber.Color3,
					TextSize = Cfg.Text.EnergyNumber.Size,
					TextScaled = false,
					TextWrapped = false,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextStrokeTransparency = Cfg.Text.EnergyNumber.StrokeTransparency,
					ZIndex = 3,
				}),
			}),

			Profile = React.createElement("Frame", {
				Name = "Profile",
				BackgroundColor3 = Color3.fromRGB(255, 0, 4),
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Position = L.Profile.Position,
				Size = L.Profile.Size,
				ZIndex = 2,
			}, {
				ImageLabel = React.createElement("ImageLabel", {
					Name = "ImageLabel",
					BackgroundTransparency = 0,
					BorderSizePixel = 0,
					Position = L.ProfileImage.Position,
					Size = L.ProfileImage.Size,
					Image = ASSETS.ProfilePlaceholder,
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 1,
				}),
			}),

			HP = React.createElement(HpBar, {
				name = "HP",
				position = L.HpBar.Position,
				size = L.HpBar.Size,
				zIndex = 1,
				backgroundColor3 = COLORS.HpBg,
				fillColor3 = COLORS.HpTrack,
				fillFraction = hpFrac,
			}),

			Energy = React.createElement("Frame", {
				Name = "Energy",
				BackgroundColor3 = COLORS.EnergyBg,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Visible = showCombatResources,
				Position = L.EnergyBar.Position,
				Size = L.EnergyBar.Size,
				ClipsDescendants = true,
				ZIndex = 1,
			}, {
				Fill = React.createElement("Frame", {
					Name = "EnergyRegenFill",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 0, 0.5, 0),
					Size = energyFillBinding,
					BackgroundColor3 = COLORS.EnergyRegenFill,
					BackgroundTransparency = PILL_GAUGE_OVERLAY_TRANSPARENCY,
					BorderSizePixel = 0,
				}),
			}),

			HpLabel = React.createElement("TextLabel", {
				Name = "HP label",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = L.HpLabel.Position,
				Size = L.HpLabel.Size,
				Font = Enum.Font.Code,
				Text = hpLabelText,
				TextColor3 = Cfg.Text.HpLabel.Color3,
				TextSize = Cfg.Text.HpLabel.Size,
				TextScaled = true,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextStrokeTransparency = Cfg.Text.HpLabel.StrokeTransparency,
				ZIndex = 2,
			}),
		}),
	})
end

return BattleEnergyCluster
