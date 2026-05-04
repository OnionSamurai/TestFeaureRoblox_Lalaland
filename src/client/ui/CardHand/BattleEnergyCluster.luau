--[[
	Orb stack inside OrbClip (all circle-clipped): Layer1 HP drain → Layer2 mid → Layer3 highlight on top.
	Pill regen strip: 0→1 only while energy < max; at max (no next-tick cooldown) gauge stays empty (0).
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

export type ClusterProps = {
	energyCurrent: number,
	energyMax: number,
	nextEnergyServerTime: number,
	regenPeriod: number,
}

local LUCKIEST = Font.new(
	"rbxasset://fonts/families/LuckiestGuy.json",
	Enum.FontWeight.Bold,
	Enum.FontStyle.Normal
)

local LAYER_POS = UDim2.new(0, 0, 2.365703721807222e-7, 0)
local LAYER_SIZE = UDim2.new(0, 128, 0, 128)

local CYAN = Color3.fromRGB(0, 255, 255)
local LOW_ORB = Color3.fromRGB(255, 80, 80)
local NORMAL_ORB_FILL = Color3.fromRGB(200, 245, 255)
local PILL_GAUGE_OVERLAY_TRANSPARENCY = 0.42

local ASSETS = {
	orbLayer1 = "rbxassetid://71088107685712",
	orbLayer2 = "rbxassetid://122957243123184",
	orbLayer3 = "rbxassetid://108843171579224",
	pillBar = "rbxassetid://76410474217959",
	pillEnergyIcon = "rbxassetid://123038778765369",
	cardButton = "rbxassetid://117172844682311",
}

--- Bottom-fill: gradient axis top→bottom (Rotation 90). Top [0, cut) hides fill; bottom shows fill. cut = 1 - energyFrac.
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
	-- Full energy: regen timer is off server-side; never show a “charging” strip toward +1.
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

local PILL_BAR_POS = UDim2.new(0.07799097150564194, 0, 0, 0)
local PILL_BAR_SIZE = UDim2.new(0, 110, 0, 28)
local PILL_MASK_INSET_X = 4
local PILL_MASK_INSET_Y = 3
local PILL_MASK_CORNER = UDim.new(0, 8)
--- Match inset/corner to `pillBar` art by eye; Roblox won’t clip to arbitrary PNG silhouette without extra setup.

local ORB_CORNER = UDim.new(1, 0)

local function BattleEnergyCluster(props: ClusterProps)
	local propsRef = React.useRef(props)
	propsRef.current = props

	local energyText = tostring(props.energyCurrent)
	local maxText = string.format("%d/%d", props.energyCurrent, props.energyMax)
	local maxE = math.max(props.energyMax, 1)
	local energyFrac = math.clamp(props.energyCurrent / maxE, 0, 1)

	local fillColor = if energyFrac < 0.3 then LOW_ORB else NORMAL_ORB_FILL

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

	local pillFillSizeBinding = pillRegenBinding:map(function(p: number): UDim2
		return UDim2.new(math.clamp(p, 0, 1), 0, 1, 0)
	end)

	return React.createElement("Frame", {
		Name = "Body",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0, 135, 0, 194),
		BackgroundColor3 = Color3.fromRGB(255, 0, 4),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 1,
	}, {
		orb = React.createElement("Frame", {
			Name = "orb",
			Position = UDim2.new(0.017095156013965607, 0, -0.052691273391246796, 0),
			Size = UDim2.new(0, 130, 0, 129),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, {
			OrbClip = React.createElement("Frame", {
				Name = "OrbClip",
				Position = LAYER_POS,
				Size = LAYER_SIZE,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 1,
			}, {
				Round = React.createElement("UICorner", { CornerRadius = ORB_CORNER }),
				Layer1 = React.createElement("ImageLabel", {
					Name = "Layer1",
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 0, 0, 0),
					Size = UDim2.new(1, 0, 1, 0),
					Image = ASSETS.orbLayer1,
					ImageColor3 = fillColor,
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 1,
				}, {
					ImgRound = React.createElement("UICorner", { CornerRadius = ORB_CORNER }),
					Drain = React.createElement("UIGradient", layer1DrainGradient),
				}),
				Layer2Mid = React.createElement("ImageLabel", {
					Name = "Layer2",
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 0, 0, 0),
					Size = UDim2.new(1, 0, 1, 0),
					Image = ASSETS.orbLayer2,
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 2,
				}, {
					L2Round = React.createElement("UICorner", { CornerRadius = ORB_CORNER }),
				}),
				Layer3Highlight = React.createElement("ImageLabel", {
					Name = "Layer3Highlight",
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 0, 0, 0),
					Size = UDim2.new(1, 0, 1, 0),
					Image = ASSETS.orbLayer3,
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 3,
				}, {
					HiRound = React.createElement("UICorner", { CornerRadius = ORB_CORNER }),
				}),
			}),
			EnergyNumber = React.createElement("TextLabel", {
				Name = "ENergy Number",
				BackgroundTransparency = 1,
				Position = UDim2.new(0.071070097386837, 0, 0.21465235948562622, 0),
				Size = UDim2.new(0, 111, 0, 74),
				FontFace = LUCKIEST,
				TextSize = 14,
				TextColor3 = Color3.fromRGB(0, 0, 0),
				Text = energyText,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextScaled = false,
				TextWrapped = false,
				TextStrokeTransparency = 1,
				ZIndex = 10,
			}),
		}),

		Pill = React.createElement("Frame", {
			Name = "Pill",
			Position = UDim2.new(0.008697509765625, 0, 0.4747301936149597, 0),
			Size = UDim2.new(0, 133, 0, 28),
			BackgroundColor3 = Color3.fromRGB(69, 112, 255),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, {
			PillBarSlot = React.createElement("Frame", {
				Name = "PillBarSlot",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = PILL_BAR_POS,
				Size = PILL_BAR_SIZE,
				ZIndex = 2,
			}, {
				BarTrack = React.createElement("ImageLabel", {
					Name = "ImageLabel",
					BackgroundTransparency = 1,
					Position = UDim2.fromScale(0, 0),
					Size = UDim2.fromScale(1, 1),
					Image = ASSETS.pillBar,
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 1,
				}),
				GaugeMask = React.createElement("Frame", {
					Name = "EnergyGaugeMask",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Position = UDim2.new(0, PILL_MASK_INSET_X, 0, PILL_MASK_INSET_Y),
					Size = UDim2.new(1, -2 * PILL_MASK_INSET_X, 1, -2 * PILL_MASK_INSET_Y),
					ClipsDescendants = true,
					ZIndex = 2,
				}, {
					MaskCorner = React.createElement("UICorner", { CornerRadius = PILL_MASK_CORNER }),
					Fill = React.createElement("Frame", {
						Name = "EnergyGaugeFill",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, 0, 0.5, 0),
						Size = pillFillSizeBinding,
						BackgroundColor3 = CYAN,
						BackgroundTransparency = PILL_GAUGE_OVERLAY_TRANSPARENCY,
						BorderSizePixel = 0,
						ZIndex = 1,
					}),
				}),
			}),
			Energy = React.createElement("ImageLabel", {
				Name = "Energy",
				BackgroundTransparency = 1,
				Position = UDim2.new(0.1856653243303299, 0, 0.1022164449095726, 0),
				Size = UDim2.new(0, 24, 0, 22),
				Image = ASSETS.pillEnergyIcon,
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 6,
			}),
			MaxEnergy = React.createElement("TextLabel", {
				Name = "MaxEnergy",
				BackgroundTransparency = 1,
				Position = UDim2.new(0.23829679191112518, 0, 0.008832658641040325, 0),
				Size = UDim2.new(0, 89, 0, 28),
				FontFace = LUCKIEST,
				TextSize = 14,
				TextColor3 = Color3.fromRGB(255, 255, 255),
				Text = maxText,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextScaled = false,
				TextWrapped = false,
				TextStrokeTransparency = 1,
				ZIndex = 7,
			}),
		}),

		CardButton = React.createElement("ImageButton", {
			Name = "CardButton",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Position = UDim2.new(0.28835099935531616, 0, 0.6203349232673645, 0),
			Size = UDim2.new(0, 57, 0, 79),
			Image = ASSETS.cardButton,
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = 1,
		}),
	})
end

return BattleEnergyCluster
