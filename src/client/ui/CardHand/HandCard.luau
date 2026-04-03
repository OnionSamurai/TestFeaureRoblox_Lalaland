--[[
	Single hand card: grid slot, fan pose, hover spring lift, click to use.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
-- react-flipper depends on core-packages React, not jsdotlua/react — hooks break. Drive Flipper from this React via useBinding.
local Flipper = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("flipper"))

local Constants = require(script.Parent:WaitForChild("Constants"))

export type CardProps = {
	index: number,
	cardId: string,
	label: string,
	handSize: number,
}

local function HandCard(props: CardProps)
	local isHovered, setHovered = React.useState(false)

	local liftBinding, setLift = React.useBinding(0)
	local motorRef = React.useRef(nil :: any)
	local stepConnRef = React.useRef(nil :: RBXScriptConnection?)

	React.useLayoutEffect(function()
		local motor = Flipper.SingleMotor.new(0)
		motorRef.current = motor
		local conn = motor:onStep(function(value: number)
			setLift(value)
		end)
		stepConnRef.current = conn
		return function()
			if stepConnRef.current then
				stepConnRef.current:Disconnect()
				stepConnRef.current = nil
			end
			motor:destroy()
			motorRef.current = nil
		end
	end, {})

	React.useEffect(function()
		local motor = motorRef.current
		if motor then
			local target = (isHovered and Constants.HOVER_LIFT_PX) or 0
			motor:setGoal(
				Flipper.Spring.new(target, {
					frequency = Constants.SPRING_FREQUENCY,
					dampingRatio = Constants.SPRING_DAMPING,
				})
			)
		end
	end, { isHovered })

	local mid = (props.handSize + 1) / 2
	local delta = props.index - mid
	local fanRotation = delta * Constants.FAN_ANGLE_PER_STEP
	local arcYOffset = -(delta * delta) * Constants.ARC_OFFSET_PER_STEP_SQ
	local baseBottomOffset = Constants.BASE_BOTTOM_OFFSET_PX + arcYOffset

	local positionBinding = liftBinding:map(function(lift: number)
		return UDim2.new(0.5, 0, 1, baseBottomOffset + lift)
	end)

	local zIndex = if isHovered then 30 else props.index

	return React.createElement(
		"Frame",
		{
			LayoutOrder = props.index,
			BackgroundTransparency = 1,
			ZIndex = zIndex,
			ClipsDescendants = false,
		},
		{
			Pivot = React.createElement(
				"Frame",
				{
					AnchorPoint = Vector2.new(0.5, 1),
					Position = positionBinding,
					Size = UDim2.fromOffset(Constants.CARD_WIDTH, Constants.CARD_HEIGHT),
					BackgroundTransparency = 1,
					Rotation = fanRotation,
				},
				{
					Face = React.createElement(
						"TextButton",
						{
							Size = UDim2.fromScale(1, 1),
							BackgroundColor3 = Color3.fromRGB(42, 48, 62),
							BorderSizePixel = 0,
							Text = "",
							AutoButtonColor = false,
							ZIndex = 1,
							[React.Event.MouseEnter] = function()
								setHovered(true)
							end,
							[React.Event.MouseLeave] = function()
								setHovered(false)
							end,
							[React.Event.Activated] = function()
								print("use card", props.index, props.cardId)
							end,
						},
						{
							Corner = React.createElement("UICorner", {
								CornerRadius = UDim.new(0, 8),
							}),
							Stroke = React.createElement("UIStroke", {
								Color = Color3.fromRGB(120, 132, 160),
								Thickness = 1.5,
								Transparency = 0.35,
							}),
							Label = React.createElement("TextLabel", {
								Size = UDim2.new(1, -12, 1, -12),
								Position = UDim2.fromOffset(6, 6),
								BackgroundTransparency = 1,
								Font = Enum.Font.GothamMedium,
								TextSize = 16,
								TextColor3 = Color3.fromRGB(230, 235, 245),
								TextWrapped = true,
								TextXAlignment = Enum.TextXAlignment.Center,
								TextYAlignment = Enum.TextYAlignment.Center,
								Text = props.label,
							}),
						}
					),
				}
			),
		}
	)
end

return HandCard
