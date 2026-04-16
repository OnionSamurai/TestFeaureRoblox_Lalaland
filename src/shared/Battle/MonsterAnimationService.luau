--[[
	Spritesheet layout for monster UI: asset id, texture pixel size, grid, and named frame ranges.
	Row-major 1-based indices (left-to-right, then next row).
]]

export type AnimationRange = {
	name: string,
	from: number,
	to: number,
}

export type MonsterSpriteSheetConfig = {
	imageAssetId: string | number,
	textureWidthPx: number,
	textureHeightPx: number,
	gridColumns: number,
	gridRows: number,
	ranges: { AnimationRange },
}

export type FrameRect = {
	offsetX: number,
	offsetY: number,
	width: number,
	height: number,
}

--- Monster catalog row that may carry an embedded `spriteSheet` (see Data/Battle/Monster/*).
export type MonsterDefLike = { spriteSheet: MonsterSpriteSheetConfig? }

local MonsterAnimationService = {}

function MonsterAnimationService.getSpriteSheet(monsterDef: MonsterDefLike): MonsterSpriteSheetConfig?
	return monsterDef.spriteSheet
end

local function totalCells(config: MonsterSpriteSheetConfig): number
	return config.gridColumns * config.gridRows
end

function MonsterAnimationService.normalizeAssetUri(imageAssetId: string | number): string
	if type(imageAssetId) == "number" then
		return `rbxassetid://{imageAssetId}`
	end
	local s = imageAssetId :: string
	if string.find(s, "^rbxassetid://") or string.find(s, "^rbxthumb://") then
		return s
	end
	return `rbxassetid://{s}`
end

--- Returns nil, errMessage on failure.
function MonsterAnimationService.validate(config: MonsterSpriteSheetConfig): (boolean, string?)
	if type(config.imageAssetId) ~= "number" and (type(config.imageAssetId) ~= "string" or (config.imageAssetId :: string) == "") then
		return false, "imageAssetId must be a non-empty string or number"
	end
	if type(config.textureWidthPx) ~= "number" or config.textureWidthPx <= 0 then
		return false, "textureWidthPx must be a positive number"
	end
	if type(config.textureHeightPx) ~= "number" or config.textureHeightPx <= 0 then
		return false, "textureHeightPx must be a positive number"
	end
	if type(config.gridColumns) ~= "number" or config.gridColumns < 1 or config.gridColumns ~= math.floor(config.gridColumns) then
		return false, "gridColumns must be a positive integer"
	end
	if type(config.gridRows) ~= "number" or config.gridRows < 1 or config.gridRows ~= math.floor(config.gridRows) then
		return false, "gridRows must be a positive integer"
	end
	if type(config.ranges) ~= "table" then
		return false, "ranges must be a table"
	end

	local cells = totalCells(config)
	for i, r in config.ranges do
		if type(r) ~= "table" or type(r.name) ~= "string" or r.name == "" then
			return false, `ranges[{i}] must have a non-empty string name`
		end
		if type(r.from) ~= "number" or type(r.to) ~= "number" then
			return false, `ranges[{i}] from/to must be numbers`
		end
		if r.from ~= math.floor(r.from) or r.to ~= math.floor(r.to) then
			return false, `ranges[{i}] from/to must be integers`
		end
		if r.from < 1 or r.to < r.from then
			return false, `ranges[{i}] must satisfy 1 <= from <= to`
		end
		if r.to > cells then
			return false, `ranges[{i}] to exceeds grid size ({cells} cells)`
		end
	end

	return true, nil
end

--- 1-based frame index, row-major.
function MonsterAnimationService.frameIndexToRect(config: MonsterSpriteSheetConfig, frameIndex: number): FrameRect
	local cells = totalCells(config)
	assert(frameIndex >= 1 and frameIndex <= cells and frameIndex == math.floor(frameIndex), "frameIndex out of range")

	local col = (frameIndex - 1) % config.gridColumns
	local row = math.floor((frameIndex - 1) / config.gridColumns)

	local cellW = config.textureWidthPx / config.gridColumns
	local cellH = config.textureHeightPx / config.gridRows

	return {
		offsetX = math.floor(col * cellW),
		offsetY = math.floor(row * cellH),
		width = math.floor(cellW),
		height = math.floor(cellH),
	}
end

function MonsterAnimationService.findRange(config: MonsterSpriteSheetConfig, rangeName: string): AnimationRange?
	for _, r in config.ranges do
		if r.name == rangeName then
			return r
		end
	end
	return nil
end

--- Inclusive frame indices for a named clip.
function MonsterAnimationService.getFrameIndicesForRange(config: MonsterSpriteSheetConfig, rangeName: string): { number }
	local r = MonsterAnimationService.findRange(config, rangeName)
	if not r then
		return {}
	end
	local out: { number } = {}
	for i = r.from, r.to do
		table.insert(out, i)
	end
	return out
end

function MonsterAnimationService.getFrameRectsForRange(config: MonsterSpriteSheetConfig, rangeName: string): { FrameRect }
	local indices = MonsterAnimationService.getFrameIndicesForRange(config, rangeName)
	local out: { FrameRect } = {}
	for _, idx in indices do
		table.insert(out, MonsterAnimationService.frameIndexToRect(config, idx))
	end
	return out
end

function MonsterAnimationService.preferredFlipbookRangeName(config: MonsterSpriteSheetConfig): string
	for _, r in config.ranges do
		if r.name == "idle" then
			return "idle"
		end
	end
	if config.ranges[1] then
		return config.ranges[1].name
	end
	return "idle"
end

--- Frame list for world/UI flipbook; `rangeName` nil/empty uses idle (else first defined range), then cell 1.
function MonsterAnimationService.flipbookFrameIndices(config: MonsterSpriteSheetConfig, rangeName: string?): { number }
	local name = rangeName
	if not name or name == "" then
		name = MonsterAnimationService.preferredFlipbookRangeName(config)
	end
	local frames = MonsterAnimationService.getFrameIndicesForRange(config, name)
	if #frames > 0 then
		return frames
	end
	if config.ranges[1] then
		return MonsterAnimationService.getFrameIndicesForRange(config, config.ranges[1].name)
	end
	local cells = totalCells(config)
	if cells >= 1 then
		return { 1 }
	end
	return {}
end

function MonsterAnimationService.applyFrameToImageLabel(label: ImageLabel, config: MonsterSpriteSheetConfig, frameIndex: number)
	local r = MonsterAnimationService.frameIndexToRect(config, frameIndex)
	label.Image = MonsterAnimationService.normalizeAssetUri(config.imageAssetId)
	label.ImageRectOffset = Vector2.new(r.offsetX, r.offsetY)
	label.ImageRectSize = Vector2.new(r.width, r.height)
end

return MonsterAnimationService
