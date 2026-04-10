--[[
	Inventory UI root (React).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Config = require(script.Parent:WaitForChild("InventoryConfig"))
local Store = require(script.Parent:WaitForChild("InventoryStore"))

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"):WaitForChild("Registry"))

type TabId = "utility" | "craft" | "all"

local function buildVisibleRows(tab: TabId, stash: { [string]: number })
	local rows = {}
	for _, def in ipairs(Items.DEFS) do
		local count = stash[def.id] or 0
		if count > 0 or tab == "all" then
			if tab == "all" or def.category == tab then
				table.insert(rows, {
					id = def.id,
					label = def.label,
					category = def.category,
					count = count,
					description = def.description,
				})
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.category ~= b.category then
			return a.category < b.category
		end
		return a.label < b.label
	end)
	return rows
end

local function TabButton(props: { id: TabId, active: boolean, text: string, onClick: () -> () })
	return React.createElement("TextButton", {
		Name = "Tab_" .. props.id,
		Size = UDim2.new(0, 120, 0, Config.TAB_HEIGHT),
		BackgroundColor3 = if props.active then Color3.fromRGB(38, 56, 74) else Color3.fromRGB(26, 34, 42),
		TextColor3 = Color3.fromRGB(235, 245, 255),
		Font = Enum.Font.GothamSemibold,
		TextSize = 16,
		Text = props.text,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		[React.Event.Activated] = props.onClick,
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 8) }),
		Stroke = React.createElement("UIStroke", {
			Thickness = 1,
			Color = if props.active then Color3.fromRGB(110, 180, 235) else Color3.fromRGB(60, 80, 95),
			Transparency = 0.2,
		}),
	})
end

local function ItemCell(row)
	return React.createElement("Frame", {
		Name = "Item_" .. row.id,
		BackgroundColor3 = Color3.fromRGB(20, 24, 28),
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(Config.CELL_W, Config.CELL_H),
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 10) }),
		Stroke = React.createElement("UIStroke", {
			Thickness = 1,
			Color = Color3.fromRGB(60, 80, 95),
			Transparency = 0.35,
		}),
		Label = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.new(1, -20, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = row.label,
			TextColor3 = Color3.fromRGB(235, 245, 255),
			Font = Enum.Font.GothamSemibold,
			TextSize = 14,
		}),
		Kind = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 32),
			Size = UDim2.new(1, -20, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.upper(row.category),
			TextColor3 = if row.category == "utility" then Color3.fromRGB(150, 220, 255) else Color3.fromRGB(190, 255, 200),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextTransparency = 0.12,
		}),
		Count = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -10, 1, -8),
			Size = UDim2.fromOffset(60, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = ("x%d"):format(row.count),
			TextColor3 = Color3.fromRGB(255, 235, 170),
			Font = Enum.Font.GothamBold,
			TextSize = 14,
		}),
	})
end

return function()
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local uiScale, setUiScale = React.useState(Config.computeUiScale(viewport))

	local snap, setSnap = React.useState(Store.get())
	local tab, setTab = React.useState("all" :: TabId)

	React.useEffect(function()
		Store.start()
		local unsub = Store.subscribe(function(s)
			setSnap(s)
		end)
		return function()
			unsub()
		end
	end, {})

	React.useEffect(function()
		local conn = UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(function()
			if workspace.CurrentCamera then
				setUiScale(Config.computeUiScale(workspace.CurrentCamera.ViewportSize))
			end
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	React.useEffect(function()
		if not workspace.CurrentCamera then
			return
		end
		local cam = workspace.CurrentCamera
		local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setUiScale(Config.computeUiScale(cam.ViewportSize))
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	local rows = buildVisibleRows(tab, snap.itemStash)

	local gridChildren: { [string]: any } = {
		Layout = React.createElement("UIGridLayout", {
			CellSize = UDim2.fromOffset(Config.CELL_W, Config.CELL_H),
			CellPadding = UDim2.fromOffset(Config.CELL_PAD_X, Config.CELL_PAD_Y),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for i, row in ipairs(rows) do
		gridChildren["Cell_" .. row.id] = React.createElement(ItemCell, row)
	end

	return React.createElement("Frame", {
		Name = "InventoryRoot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Config.PANEL_WIDTH, Config.PANEL_HEIGHT),
		BackgroundColor3 = Color3.fromRGB(12, 14, 16),
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
	}, {
		UiScale = React.createElement("UIScale", { Scale = uiScale }),
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 14) }),
		Stroke = React.createElement("UIStroke", {
			Thickness = 1,
			Color = Color3.fromRGB(70, 95, 115),
			Transparency = 0.25,
		}),
		Header = React.createElement("Frame", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 70),
			BackgroundTransparency = 1,
		}, {
			Title = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(Config.PADDING, 10),
				Size = UDim2.new(1, -2 * Config.PADDING, 0, 26),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "Inventory",
				TextColor3 = Color3.fromRGB(235, 245, 255),
				Font = Enum.Font.GothamBlack,
				TextSize = 22,
			}),
			Meta = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(Config.PADDING, 38),
				Size = UDim2.new(1, -2 * Config.PADDING, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = ("Gold %d   •   Exp %d   •   Items %d"):format(
					math.floor(snap.coins),
					math.floor(snap.experience),
					#rows
				),
				TextColor3 = Color3.fromRGB(185, 205, 220),
				Font = Enum.Font.Gotham,
				TextSize = 14,
			}),
		}),
		Tabs = React.createElement("Frame", {
			Name = "Tabs",
			Position = UDim2.fromOffset(Config.PADDING, 76),
			Size = UDim2.new(1, -2 * Config.PADDING, 0, Config.TAB_HEIGHT),
			BackgroundTransparency = 1,
		}, {
			List = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 10),
			}),
			All = React.createElement(TabButton, {
				id = "all",
				text = "All",
				active = tab == "all",
				onClick = function()
					setTab("all")
				end,
			}),
			Util = React.createElement(TabButton, {
				id = "utility",
				text = "Utility",
				active = tab == "utility",
				onClick = function()
					setTab("utility")
				end,
			}),
			Craft = React.createElement(TabButton, {
				id = "craft",
				text = "Craft",
				active = tab == "craft",
				onClick = function()
					setTab("craft")
				end,
			}),
		}),
		Body = React.createElement("ScrollingFrame", {
			Name = "Body",
			Position = UDim2.fromOffset(Config.PADDING, 76 + Config.TAB_HEIGHT + 10),
			Size = UDim2.new(1, -2 * Config.PADDING, 1, -(76 + Config.TAB_HEIGHT + 10 + Config.PADDING)),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 8,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.fromOffset(0, 0),
		}, gridChildren),
		Hint = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -12, 1, -10),
			Size = UDim2.fromOffset(320, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "Press I to close",
			TextColor3 = Color3.fromRGB(150, 170, 185),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextTransparency = 0.2,
		}),
	})
end

