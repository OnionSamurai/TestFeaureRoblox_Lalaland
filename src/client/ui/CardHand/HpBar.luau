local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

export type HpBarProps = {
	name: string?,
	position: UDim2,
	size: UDim2,
	zIndex: number?,
	backgroundColor3: Color3,
	backgroundTransparency: number?,
	fillColor3: Color3,
	fillTransparency: number?,
	fillFraction: number,
	children: { [string]: any }?,
}

local function HpBar(props: HpBarProps)
	local fill = math.clamp(props.fillFraction, 0, 1)
	local children: { [string]: any } = {
		Fill = React.createElement("Frame", {
			Name = "HpFill",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.new(fill, 0, 1, 0),
			BackgroundColor3 = props.fillColor3,
			BackgroundTransparency = props.fillTransparency or 0,
			BorderSizePixel = 0,
		}),
	}
	if props.children then
		for k, v in pairs(props.children) do
			children[k] = v
		end
	end

	return React.createElement("Frame", {
		Name = props.name or "HP",
		BackgroundColor3 = props.backgroundColor3,
		BackgroundTransparency = props.backgroundTransparency or 0,
		BorderSizePixel = 0,
		Position = props.position,
		Size = props.size,
		ClipsDescendants = true,
		ZIndex = props.zIndex or 1,
	}, children)
end

return HpBar
