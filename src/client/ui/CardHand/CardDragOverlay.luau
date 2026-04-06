--[[
	In-hand targeting chrome: bright rotating glow + four wobbly edge bars with clockwise pulse.
	Only mounted active while player is holding a card for world targeting.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Config = require(script.Parent:WaitForChild("CardHandConfig"))

export type OverlayProps = {
	active: boolean,
}

local function CardDragOverlay(props: OverlayProps)
	local animT, setAnimT = React.useState(0.0)

	React.useEffect(function()
		if not props.active then
			return
		end
		local janitor = Janitor.new()
		janitor:Add(
			RunService.Heartbeat:Connect(function()
				setAnimT(os.clock())
			end),
			"Disconnect"
		)
		return function()
			janitor:Destroy()
		end
	end, { props.active })

	if not props.active then
		return React.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
		})
	end

	local t = animT
	local wobble = math.sin(t * Config.DRAG_EDGE_WIGGLE_SPEED) * Config.DRAG_EDGE_WIGGLE_PX
		+ math.sin(t * (Config.DRAG_EDGE_WIGGLE_SPEED * 1.7)) * (Config.DRAG_EDGE_WIGGLE_PX * 0.45)
	local thick = Config.DRAG_EDGE_THICKNESS
	local rot = (t * Config.DRAG_GLOW_ROTATION_SPEED) % 360

	local function edgePulse(edgeIndex: number): number
		local phase = t * Config.DRAG_EDGE_PULSE_SPEED - (edgeIndex - 1) * (math.pi / 2)
		return 0.22 + 0.55 * (0.5 + 0.5 * math.sin(phase))
	end

	local function edgeColor(edgeIndex: number): Color3
		local p = edgePulse(edgeIndex)
		return Color3.new(0.75 + 0.25 * p, 0.92, 0.98)
	end

	local function edgeTrans(edgeIndex: number): number
		return 0.15 + 0.55 * (1 - edgePulse(edgeIndex))
	end

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		ClipsDescendants = false,
	}, {
		Glow = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 14, 1, 14),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = Config.DRAG_GLOW_BACKGROUND_TRANSPARENCY,
			BorderSizePixel = 0,
		}, {
			Corner = React.createElement("UICorner", {
				CornerRadius = UDim.new(0, 12),
			}),
			Grad = React.createElement("UIGradient", {
				Rotation = rot,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(0.25, Color3.fromRGB(200, 240, 255)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 220)),
					ColorSequenceKeypoint.new(0.75, Color3.fromRGB(200, 240, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.5),
					NumberSequenceKeypoint.new(0.35, 0.08),
					NumberSequenceKeypoint.new(0.5, 0.12),
					NumberSequenceKeypoint.new(0.65, 0.08),
					NumberSequenceKeypoint.new(1, 0.5),
				}),
			}),
		}),

		Top = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, wobble, 0, -4 + wobble * 0.3),
			Size = UDim2.new(1, 12, 0, thick),
			BackgroundColor3 = edgeColor(1),
			BackgroundTransparency = edgeTrans(1),
			BorderSizePixel = 0,
		}, {
			C = React.createElement("UICorner", { CornerRadius = UDim.new(0, 2) }),
		}),
		Right = React.createElement("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 4 - wobble * 0.3, 0.5, wobble),
			Size = UDim2.new(0, thick, 1, 12),
			BackgroundColor3 = edgeColor(2),
			BackgroundTransparency = edgeTrans(2),
			BorderSizePixel = 0,
		}, {
			C = React.createElement("UICorner", { CornerRadius = UDim.new(0, 2) }),
		}),
		Bottom = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, -wobble * 0.4, 1, 4 - wobble),
			Size = UDim2.new(1, 12, 0, thick),
			BackgroundColor3 = edgeColor(3),
			BackgroundTransparency = edgeTrans(3),
			BorderSizePixel = 0,
		}, {
			C = React.createElement("UICorner", { CornerRadius = UDim.new(0, 2) }),
		}),
		Left = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -4 + wobble * 0.2, 0.5, -wobble),
			Size = UDim2.new(0, thick, 1, 12),
			BackgroundColor3 = edgeColor(4),
			BackgroundTransparency = edgeTrans(4),
			BorderSizePixel = 0,
		}, {
			C = React.createElement("UICorner", { CornerRadius = UDim.new(0, 2) }),
		}),
	})
end

return CardDragOverlay
