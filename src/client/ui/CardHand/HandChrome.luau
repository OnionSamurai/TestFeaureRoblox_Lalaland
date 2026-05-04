--[[
	Bottom HUD: scraped energy cluster (left), generator wheels (top center), plays + deck (right).
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Constants = require(script.Parent:WaitForChild("Constants"))
local BattleEnergyCluster = require(script.Parent:WaitForChild("BattleEnergyCluster"))

local function formatHpInt(value: number): string
	return tostring(math.max(0, math.floor(value + 0.5)))
end

export type WheelEntry = {
	generatorId: string,
	label: string,
	progress01: number,
	ready: boolean,
}

export type ChromeProps = {
	energyCurrent: number,
	energyMax: number,
	nextEnergyServerTime: number,
	regenPeriod: number,
	playsCurrent: number,
	playsMax: number,
	handCount: number,
	handMax: number,
	playerHpCurrent: number,
	playerHpMax: number,
	wheels: { WheelEntry }?,
	uiScale: number,
	monsterPreview: {
		battleTargetId: string,
		displayName: string,
		hpCurrent: number,
		hpMax: number,
		shieldCurrent: number,
		shieldMax: number,
	}?,
	rewardPreview: {
		goldGainMul: number,
		expGainMul: number,
	}?,
	spellCooldowns: { { spellId: string, cooldownEndsAtServerTime: number } }?,
	reinforcementCount: number?,
}

--- Smooth fill between server snapshots so the draw-cycle wheel reads as a continuous cooldown.
local function GeneratorWheelSlot(props: { w: WheelEntry, order: number })
	local w = props.w
	local targetRef = React.useRef(w.progress01)
	targetRef.current = w.progress01
	local curRef = React.useRef(math.clamp(w.progress01, 0, 1))
	local _, setAnim = React.useState(0)

	React.useEffect(function()
		local conn = RunService.RenderStepped:Connect(function(dt)
			local tgt = math.clamp(targetRef.current, 0, 1)
			local c0 = curRef.current
			local c = c0 + (tgt - c0) * math.clamp(dt * 14, 0, 1)
			if math.abs(c - tgt) < 0.002 then
				c = tgt
			end
			curRef.current = c
			if math.abs(c - c0) > 1e-5 or math.abs(tgt - c0) > 1e-5 then
				setAnim(function(n)
					return n + 1
				end)
			end
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	local fill = math.clamp(curRef.current, 0, 1)
	local readyGlow = w.ready
	return React.createElement("Frame", {
		Name = "Wheel_" .. w.generatorId,
		LayoutOrder = props.order,
		Size = UDim2.fromOffset(44, 52),
		BackgroundTransparency = 1,
	}, {
		Ring = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(36, 36),
			BackgroundColor3 = Color3.fromRGB(36, 40, 48),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.2,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Stroke = React.createElement("UIStroke", {
				Color = if readyGlow then Color3.fromRGB(255, 230, 140) else Color3.fromRGB(80, 88, 102),
				Thickness = if readyGlow then 2.5 else 1.5,
				Transparency = if readyGlow then 0 else 0.35,
			}),
			Fill = React.createElement("Frame", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -2),
				Size = UDim2.new(0.85, 0, fill * 0.85, 0),
				BackgroundColor3 = if readyGlow then Color3.fromRGB(255, 210, 120) else Color3.fromRGB(120, 180, 220),
				BorderSizePixel = 0,
			}, {
				FC = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			}),
		}),
		Caption = React.createElement("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = Color3.fromRGB(220, 224, 232),
			Text = string.sub(w.label, 1, 5),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	})
end

local function circleOrb(props: {
	name: string,
	color: Color3,
	strokeColor: Color3,
	anchor: Vector2,
	position: UDim2,
	size: number,
	children: any,
})
	local s = props.size
	return React.createElement(
		"Frame",
		{
			Name = props.name,
			AnchorPoint = props.anchor,
			Position = props.position,
			Size = UDim2.fromOffset(s, s),
			BackgroundColor3 = props.color,
			BorderSizePixel = 0,
			ZIndex = 2,
		},
		{
			Round = React.createElement("UICorner", {
				CornerRadius = UDim.new(1, 0),
			}),
			Stroke = React.createElement("UIStroke", {
				Color = props.strokeColor,
				Thickness = 2.5,
				Transparency = 0.15,
			}),
			Content = props.children,
		}
	)
end

local function deckBookWithLimit(props: { handCount: number, handMax: number })
	local limitText = string.format("%d/%d", props.handCount, props.handMax)
	return React.createElement("Frame", {
		Name = "DeckBook",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.fromOffset(Constants.DECK_BOOK_WIDTH, Constants.DECK_BOOK_HEIGHT),
		BackgroundColor3 = Color3.fromRGB(38, 30, 28),
		BorderSizePixel = 0,
		Rotation = Constants.DECK_BOOK_ROTATION,
		ZIndex = 1,
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 5) }),
		Stroke = React.createElement("UIStroke", {
			Color = Color3.fromRGB(18, 14, 12),
			Thickness = 2,
			Transparency = 0.2,
		}),
		Spine = React.createElement("Frame", {
			Size = UDim2.new(0, 6, 1, -10),
			Position = UDim2.new(0, 4, 0, 5),
			BackgroundColor3 = Color3.fromRGB(22, 18, 16),
			BorderSizePixel = 0,
		}, {
			SC = React.createElement("UICorner", { CornerRadius = UDim.new(0, 2) }),
		}),
		Emblem = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.55),
			Position = UDim2.fromScale(0.58, 0.55),
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = Color3.fromRGB(28, 52, 36),
			BorderSizePixel = 0,
		}, {
			EC = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			SkullDot = React.createElement("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(8, 8),
				BackgroundColor3 = Color3.fromRGB(200, 220, 200),
				BorderSizePixel = 0,
			}, {
				MC = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			}),
		}),
		LimitOverlay = React.createElement("TextLabel", {
			Name = "HandLimit",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.52, 0.38),
			Size = UDim2.new(1, -8, 0, 28),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Font = Enum.Font.GothamBlack,
			TextSize = 18,
			TextColor3 = Color3.fromRGB(255, 255, 255),
			Text = limitText,
			ZIndex = 3,
		}, {
			OC = React.createElement("UICorner", { CornerRadius = UDim.new(0, 4) }),
		}),
	})
end

local function playsOrbFraction(current: number, _max: number)
	return React.createElement("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, {
		Value = React.createElement("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0.7, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextSize = 28,
			TextColor3 = Color3.fromRGB(28, 24, 22),
			Text = formatHpInt(current),
		}),
	})
end

local function HandChrome(props: ChromeProps)
	local wheels = props.wheels or {}
	local _, setCdPulse = React.useState(0)
	React.useEffect(function()
		local sc = props.spellCooldowns
		if not sc or #sc == 0 then
			return function() end
		end
		local acc = 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			acc += dt
			if acc >= 0.1 then
				acc = 0
				setCdPulse(function(p)
					return p + 1
				end)
			end
		end)
		return function()
			conn:Disconnect()
		end
	end, { props.spellCooldowns })
	local now = Workspace:GetServerTimeNow()

	local mp = props.monsterPreview
	--- Enemy HP / shield: world `MonsterWorldHud` above each mob (hover on desktop); keep only identity + meta here.
	local encounterText = ""
	if mp then
		encounterText = mp.displayName
	end
	if props.reinforcementCount and props.reinforcementCount > 0 then
		encounterText = encounterText .. string.format("  +%d reinforcements", props.reinforcementCount)
	end

	local rp = props.rewardPreview
	local rewardText = ""
	if rp then
		rewardText = string.format("Gold ×%.2f  XP ×%.2f", rp.goldGainMul, rp.expGainMul)
	end

	local spellText = ""
	local sc = props.spellCooldowns
	if sc and #sc > 0 then
		local parts: { string } = {}
		for _, row in sc do
			local left = math.max(0, row.cooldownEndsAtServerTime - now)
			table.insert(parts, string.format("%s %.1fs", row.spellId, left))
		end
		spellText = table.concat(parts, "  ")
	end

	local wheelChildren: { [string]: any } = {
		L = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for i, w in wheels do
		wheelChildren["W" .. i] = React.createElement(GeneratorWheelSlot, {
			key = w.generatorId,
			w = w,
			order = i,
		})
	end

	return React.createElement("Frame", {
		Name = "HandChrome",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		GeneratorRow = React.createElement("Frame", {
			Name = "GeneratorWheels",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 2),
			Size = UDim2.new(0, math.max(160, #wheels * 54), 0, 52),
			BackgroundTransparency = 1,
			ZIndex = 6,
		}, wheelChildren),

		BattleContext = React.createElement("Frame", {
			Name = "BattleContext",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 54),
			Size = UDim2.new(0.92, 0, 0, 48),
			BackgroundTransparency = 1,
			ZIndex = 6,
		}, {
			Layout = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 2),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Encounter = React.createElement("TextLabel", {
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextSize = 12,
				TextColor3 = Color3.fromRGB(238, 240, 245),
				Text = encounterText,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Reward = React.createElement("TextLabel", {
				LayoutOrder = 2,
				Size = UDim2.new(1, 0, 0, 12),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				TextSize = 11,
				TextColor3 = Color3.fromRGB(180, 200, 230),
				Text = rewardText,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Spells = React.createElement("TextLabel", {
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, 12),
				BackgroundTransparency = 1,
				Font = Enum.Font.Code,
				TextSize = 10,
				TextColor3 = Color3.fromRGB(160, 210, 180),
				Text = spellText,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
		}),

		-- Left: scraped Body cluster (orb stack + pill + card) + regen ring inside cluster
		LeftColumn = React.createElement("Frame", {
			Name = "EnergyColumn",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, Constants.HUD_SIDE_INSET, 1, -6),
			Size = UDim2.fromOffset(148, 220),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, {
			UiScale = React.createElement("UIScale", {
				Scale = props.uiScale,
			}),
			Hud = React.createElement(BattleEnergyCluster, {
				energyCurrent = props.energyCurrent,
				energyMax = props.energyMax,
				nextEnergyServerTime = props.nextEnergyServerTime,
				regenPeriod = props.regenPeriod,
			}),
		}),

		-- Right: plays/HP cycle above deck + limit on deck
		RightColumn = React.createElement("Frame", {
			Name = "DeckColumn",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -Constants.HUD_SIDE_INSET, 1, -6),
			Size = UDim2.fromOffset(112, 200),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, {
			UiScale = React.createElement("UIScale", {
				Scale = props.uiScale,
			}),
			PlayerHpOrb = circleOrb({
				name = "PlayerHpOrb",
				color = Constants.PLAYS_ORB_FILL,
				strokeColor = Constants.PLAYS_ORB_STROKE,
				anchor = Vector2.new(0.5, 1),
				-- Sit above deck book (deck is bottom-anchored with small margin)
				position = UDim2.new(0.5, 0, 1, -(Constants.DECK_BOOK_HEIGHT + Constants.PLAYS_ORB_GAP + 4)),
				size = Constants.ORB_SIZE,
				children = playsOrbFraction(props.playerHpCurrent, props.playerHpMax),
			}),
			Deck = deckBookWithLimit({
				handCount = props.handCount,
				handMax = props.handMax,
			}),
			DarkTome = React.createElement("Frame", {
				Name = "DeckTomeAccent",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.55, 0, 1, 8),
				Size = UDim2.fromOffset(40, 32),
				BackgroundColor3 = Color3.fromRGB(24, 22, 28),
				BorderSizePixel = 0,
				Rotation = 8,
				ZIndex = 0,
			}, {
				Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	})
end

return HandChrome
