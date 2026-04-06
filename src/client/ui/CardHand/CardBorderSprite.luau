--[[
	Prebaked border sprite sheet (ImageRect), behind card face. Parent only mounts this while hovered or drag-targeting.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Config = require(script.Parent:WaitForChild("CardHandConfig"))

export type Props = {
	--- Faster loop while holding for world target (mouse down drag).
	hold: boolean,
}

local function rectForFrame(frameIndex: number): (Vector2, Vector2)
	local cols = Config.CARD_BORDER_COLS
	local fw = Config.CARD_BORDER_FRAME_W
	local fh = Config.CARD_BORDER_FRAME_H
	local col = frameIndex % cols
	local row = math.floor(frameIndex / cols)
	local offset = Vector2.new(col * fw, row * fh)
	local size = Vector2.new(fw, fh)
	return offset, size
end

local function CardBorderSprite(props: Props)
	local frameIndex, setFrameIndex = React.useState(0)

	React.useEffect(function()
		local janitor = Janitor.new()
		local acc = 0.0
		local fps = if props.hold then Config.CARD_BORDER_HOLD_FPS else Config.CARD_BORDER_HOVER_FPS

		janitor:Add(
			RunService.Heartbeat:Connect(function(dt: number)
				acc = acc + dt
				local total = Config.CARD_BORDER_FRAME_COUNT
				local f = math.floor(acc * fps) % total
				setFrameIndex(f)
			end),
			"Disconnect"
		)

		return function()
			janitor:Destroy()
		end
	end, { props.hold })

	local offset, fsize = rectForFrame(frameIndex)
	local o = Config.CARD_BORDER_OUTSET_PX
	local bw = Config.CARD_WIDTH + 2 * o	----border width offset
	local bh = Config.CARD_HEIGHT + 2 * o	----border height offset

	return React.createElement("ImageLabel", {
		Name = "CardBorderSprite",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(bw, bh),
		BackgroundTransparency = 1,
		Image = Config.CARD_BORDER_SHEET_ASSET,
		ImageColor3 = Config.CARD_BORDER_IMAGE_COLOR3,
		ImageRectOffset = offset,
		ImageRectSize = fsize,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 1,
	})
end

return CardBorderSprite
