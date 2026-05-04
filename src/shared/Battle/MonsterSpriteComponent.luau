--[[
	Shared component for world monster sprites:
	- server: build billboard + persist sprite sheet attrs
	- client: decode attrs + run flipbook stepping
]]

local HttpService = game:GetService("HttpService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MonsterAnimationService = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("MonsterAnimationService"))

local BILLBOARD_STUDS_W = 12
local BILLBOARD_STUDS_H = 18
local BILLBOARD_OFFSET_Y = 4.5
local BILLBOARD_MAX_DISTANCE = 200
local DEFAULT_FPS = 8

export type SpriteFlipbookState = {
	frameIndex: number,
	acc: number,
}

local MonsterSpriteComponent = {}

function MonsterSpriteComponent.validateSheet(sheet: MonsterAnimationService.MonsterSpriteSheetConfig?): MonsterAnimationService.MonsterSpriteSheetConfig?
	if not sheet then
		return nil
	end
	local ok = MonsterAnimationService.validate(sheet)
	if not ok then
		return nil
	end
	return sheet
end

function MonsterSpriteComponent.attachBillboard(part: BasePart, sheet: MonsterAnimationService.MonsterSpriteSheetConfig)
	part.Transparency = 1
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.CastShadow = false

	local bb = Instance.new("BillboardGui")
	bb.Name = "MonsterSpriteGui"
	-- Respect world depth/occlusion while keeping sprite lighting-independent.
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.MaxDistance = BILLBOARD_MAX_DISTANCE
	bb.Size = UDim2.fromScale(BILLBOARD_STUDS_W, BILLBOARD_STUDS_H)
	bb.StudsOffset = Vector3.new(0, BILLBOARD_OFFSET_Y, 0)
	bb.ResetOnSpawn = false
	bb.Parent = part

	local img = Instance.new("ImageLabel")
	img.Name = "Sprite"
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Size = UDim2.fromScale(1, 1)
	img.ScaleType = Enum.ScaleType.Fit
	img.Parent = bb

	local frames = MonsterAnimationService.flipbookFrameIndices(sheet, nil)
	local first = frames[1] or 1
	MonsterAnimationService.applyFrameToImageLabel(img, sheet, first)
end

function MonsterSpriteComponent.writeHostAttributes(part: BasePart, sheet: MonsterAnimationService.MonsterSpriteSheetConfig, fps: number?)
	part:SetAttribute("MonsterSpriteBillboard", true)
	part:SetAttribute("SpriteFlipbookRange", MonsterAnimationService.preferredFlipbookRangeName(sheet))
	part:SetAttribute("SpriteFlipbookFps", if typeof(fps) == "number" and fps > 0 then fps else DEFAULT_FPS)
	part:SetAttribute("SpriteSheetJson", HttpService:JSONEncode(sheet))
end

function MonsterSpriteComponent.decodeSheetFromHost(part: BasePart): MonsterAnimationService.MonsterSpriteSheetConfig?
	local raw = part:GetAttribute("SpriteSheetJson")
	if typeof(raw) ~= "string" or raw == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then
		return nil
	end
	return MonsterSpriteComponent.validateSheet(decoded :: any)
end

function MonsterSpriteComponent.resolveSpriteLabel(part: BasePart): ImageLabel?
	local bb = part:FindFirstChild("MonsterSpriteGui", true)
	if not bb or not bb:IsA("BillboardGui") then
		return nil
	end
	local img = bb:FindFirstChild("Sprite")
	if not img or not img:IsA("ImageLabel") then
		return nil
	end
	return img
end

function MonsterSpriteComponent.resolveFrames(part: BasePart, sheet: MonsterAnimationService.MonsterSpriteSheetConfig): { number }
	local rangeAttr = part:GetAttribute("SpriteFlipbookRange")
	local rangeName = if typeof(rangeAttr) == "string" and rangeAttr ~= "" then rangeAttr else nil
	return MonsterAnimationService.flipbookFrameIndices(sheet, rangeName)
end

function MonsterSpriteComponent.stepFlipbook(
	part: BasePart,
	img: ImageLabel,
	sheet: MonsterAnimationService.MonsterSpriteSheetConfig,
	frames: { number },
	state: SpriteFlipbookState,
	dt: number
)
	local forcedFrame = part:GetAttribute("SpriteForceFrame")
	if typeof(forcedFrame) == "number" then
		local fi = math.floor(forcedFrame + 0.5)
		if fi >= 1 and fi <= (sheet.gridColumns * sheet.gridRows) then
			MonsterAnimationService.applyFrameToImageLabel(img, sheet, fi)
			return
		end
	end

	local fpsAttr = part:GetAttribute("SpriteFlipbookFps")
	local fps = if typeof(fpsAttr) == "number" and fpsAttr > 0 then fpsAttr else DEFAULT_FPS
	state.acc += dt
	local step = 1 / fps
	while state.acc >= step do
		state.acc -= step
		state.frameIndex = (state.frameIndex % #frames) + 1
		MonsterAnimationService.applyFrameToImageLabel(img, sheet, frames[state.frameIndex])
	end
end

return MonsterSpriteComponent
