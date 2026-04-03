--[[
	Root React tree: decorative deck stack + UIGridLayout hand row.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Constants = require(script.Parent:WaitForChild("Constants"))
local HandCard = require(script.Parent:WaitForChild("HandCard"))

local MOCK_HAND = {
	{ id = "card_1", label = "Card 1" },
	{ id = "card_2", label = "Card 2" },
	{ id = "card_3", label = "Card 3" },
	{ id = "card_4", label = "Card 4" },
	{ id = "card_5", label = "Card 5" },
}

local function deckStackLayer()
	local children: { [string]: any } = {}
	for i = 1, 3 do
		local offset = (i - 2) * 3
		children["Deck" .. i] = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.52, offset, 1, -36 + i * 2),
			Size = UDim2.fromOffset(96, 124),
			BackgroundColor3 = Color3.fromRGB(24, 28, 38),
			BorderSizePixel = 0,
			Rotation = -2 + i,
			ZIndex = 0,
		}, {
			Corner = React.createElement("UICorner", {
				CornerRadius = UDim.new(0, 8),
			}),
			Stroke = React.createElement("UIStroke", {
				Color = Color3.fromRGB(50, 58, 72),
				Thickness = 1,
				Transparency = 0.5,
			}),
		})
	end
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
	}, children)
end

local function handGrid()
	local gridChildren: { [string]: any } = {
		Layout = React.createElement("UIGridLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellSize = UDim2.fromOffset(Constants.CELL_WIDTH, Constants.CELL_HEIGHT),
			CellPadding = UDim2.fromOffset(Constants.CELL_PADDING_X, Constants.CELL_PADDING_Y),
		}),
	}
	for i = 1, #MOCK_HAND do
		local entry = MOCK_HAND[i]
		gridChildren["Card" .. i] = React.createElement(HandCard, {
			index = i,
			cardId = entry.id,
			label = entry.label,
			handSize = Constants.HAND_SIZE,
		})
	end

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 1,
	}, gridChildren)
end

local function HandApp()
	return React.createElement(
		"Frame",
		{
			Name = "HandBar",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -Constants.HAND_BOTTOM_MARGIN),
			Size = UDim2.fromOffset(Constants.HAND_BAR_WIDTH, Constants.HAND_BAR_HEIGHT),
			BackgroundTransparency = 1,
		},
		{
			DeckStack = deckStackLayer(),
			HandRow = handGrid(),
		}
	)
end

return HandApp
