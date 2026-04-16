--[[
	Applies a red overlay tint to sprite-sheet monsters (BasePart hosts) during drag hover.
	Used instead of Roblox Highlight for non-model sprite hosts.
]]

local SpriteSheetHighlight = {}

local ACTIVE_TINT = Color3.fromRGB(255, 90, 90)
local ACTIVE_ALPHA = 0.72

local currentHost: BasePart? = nil
local previousColorByLabel: { [ImageLabel]: Color3 } = {}

local function resolveSpriteLabel(host: BasePart): ImageLabel?
	local bb = host:FindFirstChild("MonsterSpriteGui", true)
	if not bb or not bb:IsA("BillboardGui") then
		return nil
	end
	local img = bb:FindFirstChild("Sprite")
	if not img or not img:IsA("ImageLabel") then
		return nil
	end
	return img
end

local function clearCurrent()
	for label, prevColor in previousColorByLabel do
		if label and label.Parent then
			label.ImageColor3 = prevColor
		end
	end
	previousColorByLabel = {}
	currentHost = nil
end

function SpriteSheetHighlight.clear()
	clearCurrent()
end

function SpriteSheetHighlight.setHost(host: BasePart?)
	if currentHost == host then
		return
	end
	clearCurrent()
	if not host then
		return
	end
	local img = resolveSpriteLabel(host)
	if not img then
		return
	end
	previousColorByLabel[img] = img.ImageColor3
	img.ImageColor3 = img.ImageColor3:Lerp(ACTIVE_TINT, ACTIVE_ALPHA)
	currentHost = host
end

return SpriteSheetHighlight
