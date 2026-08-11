--[[
	Reusable admin panel primitives (grid / sections / scroll regions).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local T = require(script.Parent:WaitForChild("AdminPanelTokens"))

local Kit = {}

local function corner(radius: number)
	return React.createElement("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke()
	return React.createElement("UIStroke", {
		Thickness = 1,
		Color = T.COL_BORDER,
		Transparency = 0.35,
	})
end

function Kit.chip(props: { label: string, active: boolean, onClick: () -> (), width: number? })
	local w = props.width or 52
	return React.createElement("TextButton", {
		Size = UDim2.fromOffset(w, T.CHIP_H),
		Text = props.label,
		Font = T.FONT_SEMI,
		TextSize = 12,
		TextColor3 = T.COL_TEXT,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		BackgroundColor3 = if props.active then T.COL_ACCENT else T.COL_SURFACE_ALT,
		[React.Event.Activated] = props.onClick,
	}, {
		Corner = corner(T.CORNER_SM),
	})
end

function Kit.tab(props: { label: string, active: boolean, onClick: () -> () })
	return React.createElement("TextButton", {
		Size = UDim2.fromOffset(68, T.TAB_H),
		Text = props.label,
		Font = T.FONT_SEMI,
		TextSize = 13,
		TextColor3 = T.COL_TEXT,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		BackgroundColor3 = if props.active then T.COL_ACCENT else T.COL_SURFACE_ALT,
		[React.Event.Activated] = props.onClick,
	}, {
		Corner = corner(T.CORNER_SM),
	})
end

function Kit.sectionLabel(props: { text: string, layoutOrder: number? })
	return React.createElement("TextLabel", {
		LayoutOrder = props.layoutOrder,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, T.SECTION_LABEL_H),
		Font = T.FONT_SEMI,
		TextSize = 12,
		Text = string.upper(props.text),
		TextColor3 = T.COL_MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
end

function Kit.selectRow(props: {
	key: string,
	title: string,
	subtitle: string?,
	active: boolean,
	onClick: () -> (),
})
	return React.createElement("TextButton", {
		Name = props.key,
		Size = UDim2.new(1, 0, 0, T.ROW_H),
		BackgroundColor3 = if props.active then T.COL_ACCENT_DIM else T.COL_SURFACE,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		[React.Event.Activated] = props.onClick,
	}, {
		Corner = corner(T.CORNER_SM),
		Stroke = if props.active then React.createElement("UIStroke", {
			Thickness = 1,
			Color = T.COL_ACCENT,
			Transparency = 0.1,
		}) else nil,
		Title = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(1, -16, 0, 16),
			Font = T.FONT_SEMI,
			TextSize = 13,
			TextColor3 = T.COL_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = props.title,
		}),
		Subtitle = if props.subtitle and props.subtitle ~= ""
			then React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(10, 18),
				Size = UDim2.new(1, -16, 0, 14),
				Font = T.FONT_BODY,
				TextSize = 11,
				TextColor3 = T.COL_MUTED,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = props.subtitle,
			})
			else nil,
	})
end

function Kit.scrollList(props: { name: string, layoutOrder: number?, children: { [string]: any } })
	local inner = props.children
	inner.Layout = React.createElement("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, T.GAP_SM),
	})
	inner.Pad = React.createElement("UIPadding", {
		PaddingTop = UDim.new(0, T.GAP_SM),
		PaddingBottom = UDim.new(0, T.GAP_SM),
		PaddingLeft = UDim.new(0, T.GAP_SM),
		PaddingRight = UDim.new(0, T.GAP_SM),
	})

	return React.createElement("ScrollingFrame", {
		Name = props.name,
		LayoutOrder = props.layoutOrder,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = T.COL_SURFACE,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = T.COL_BORDER,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, inner)
end

function Kit.column(props: { name: string, widthScale: number, layoutOrder: number?, children: { [string]: any } })
	local kids = props.children
	kids.ColLayout = React.createElement("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, T.GAP_SM),
	})

	return React.createElement("Frame", {
		Name = props.name,
		LayoutOrder = props.layoutOrder,
		Size = UDim2.new(props.widthScale, -T.GAP_SM / 2, 1, 0),
		BackgroundTransparency = 1,
	}, kids)
end

function Kit.card(props: {
	title: string,
	description: string,
	actionLabel: string?,
	onAction: (() -> ())?,
})
	local bodyChildren: { [string]: any } = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		}),
		Pad = React.createElement("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
		Title = React.createElement("TextLabel", {
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			Font = T.FONT_SEMI,
			TextSize = 14,
			TextColor3 = T.COL_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = props.title,
		}),
		Desc = React.createElement("TextLabel", {
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 36),
			Font = T.FONT_BODY,
			TextSize = 12,
			TextColor3 = T.COL_MUTED,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = props.description,
		}),
	}

	if props.actionLabel and props.onAction then
		bodyChildren.Action = React.createElement("TextButton", {
			LayoutOrder = 3,
			Size = UDim2.fromOffset(80, 30),
			Text = props.actionLabel,
			Font = T.FONT_SEMI,
			TextSize = 13,
			TextColor3 = T.COL_TEXT,
			BackgroundColor3 = T.COL_ACCENT,
			BorderSizePixel = 0,
			[React.Event.Activated] = props.onAction,
		}, {
			Corner = corner(T.CORNER_SM),
		})
	end

	return React.createElement("Frame", {
		Size = UDim2.new(1, 0, 0, if props.actionLabel then 108 else 72),
		BackgroundColor3 = T.COL_SURFACE,
		BorderSizePixel = 0,
	}, {
		Corner = corner(T.CORNER),
		Stroke = stroke(),
		Body = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, bodyChildren),
	})
end

function Kit.primaryButton(props: { text: string, layoutOrder: number?, onClick: () -> () })
	return React.createElement("TextButton", {
		LayoutOrder = props.layoutOrder,
		Size = UDim2.new(1, 0, 0, T.BUTTON_H),
		Text = props.text,
		Font = T.FONT_SEMI,
		TextSize = 15,
		TextColor3 = T.COL_TEXT,
		BackgroundColor3 = T.COL_ACCENT,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		[React.Event.Activated] = props.onClick,
	}, {
		Corner = corner(T.CORNER),
	})
end

function Kit.ghostButton(props: { text: string, layoutOrder: number?, onClick: () -> () })
	return React.createElement("TextButton", {
		LayoutOrder = props.layoutOrder,
		Size = UDim2.new(1, 0, 0, 34),
		Text = props.text,
		Font = T.FONT_SEMI,
		TextSize = 13,
		TextColor3 = T.COL_MUTED,
		BackgroundColor3 = T.COL_SURFACE_ALT,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		[React.Event.Activated] = props.onClick,
	}, {
		Corner = corner(T.CORNER_SM),
	})
end

function Kit.statusBar(props: { text: string, ok: boolean?, layoutOrder: number? })
	local color = T.COL_MUTED
	if props.ok == true then
		color = T.COL_OK
	elseif props.ok == false then
		color = T.COL_DANGER
	end
	return React.createElement("TextLabel", {
		LayoutOrder = props.layoutOrder,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 36),
		Font = T.FONT_BODY,
		TextSize = 12,
		TextColor3 = color,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = props.text,
	})
end

function Kit.shell(props: {
	name: string,
	title: string,
	hint: string,
	anchor: Vector2,
	position: UDim2,
	onClose: () -> (),
	headerExtra: any?,
	body: any,
	footer: any,
})
	return React.createElement("Frame", {
		Name = props.name,
		AnchorPoint = props.anchor,
		Position = props.position,
		Size = UDim2.fromOffset(T.PANEL_W, T.PANEL_H),
		BackgroundColor3 = T.COL_BG,
		BorderSizePixel = 0,
	}, {
		Corner = corner(T.CORNER + 2),
		Stroke = stroke(),
		Pad = React.createElement("UIPadding", {
			PaddingTop = UDim.new(0, T.PAD),
			PaddingBottom = UDim.new(0, T.PAD),
			PaddingLeft = UDim.new(0, T.PAD),
			PaddingRight = UDim.new(0, T.PAD),
		}),
		RootLayout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP),
		}),
		Header = React.createElement("Frame", {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, T.HEADER_H),
			BackgroundTransparency = 1,
		}, {
			Title = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -72, 0, 22),
				Font = T.FONT_TITLE,
				TextSize = 18,
				TextColor3 = T.COL_TEXT,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = props.title,
			}),
			Hint = React.createElement("TextLabel", {
				Position = UDim2.fromOffset(0, 24),
				Size = UDim2.new(1, -72, 0, 16),
				BackgroundTransparency = 1,
				Font = T.FONT_BODY,
				TextSize = 11,
				TextColor3 = T.COL_MUTED,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = props.hint,
			}),
			Close = React.createElement("TextButton", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.fromOffset(64, 32),
				Text = "Close",
				Font = T.FONT_SEMI,
				TextSize = 13,
				TextColor3 = T.COL_TEXT,
				BackgroundColor3 = T.COL_SURFACE_ALT,
				BorderSizePixel = 0,
				[React.Event.Activated] = props.onClose,
			}, {
				Corner = corner(T.CORNER_SM),
			}),
			Extra = props.headerExtra,
		}),
		Body = React.createElement("Frame", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 1, -(T.HEADER_H + T.FOOTER_H + T.GAP * 2)),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
		}, props.body),
		Footer = React.createElement("Frame", {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, T.FOOTER_H),
			BackgroundTransparency = 1,
		}, props.footer),
	})
end

Kit.Tokens = T

return Kit
