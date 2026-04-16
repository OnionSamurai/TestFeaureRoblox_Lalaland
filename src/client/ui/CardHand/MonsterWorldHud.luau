--[[
	3D Billboard above the tagged world `monster`: HP / shield block + ATK cooldown wheel.
	Hover-only HP was unreliable across PC resolutions / mouse vs viewport space; HP is **always** shown here.
	Fixed pixel scale via CardHandMaster (not card-hand UIScale).
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent:WaitForChild("CardHandConfig"))
local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))
local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))

type HudRefs = {
	billboard: BillboardGui,
	hpBlock: Frame,
	hpFill: Frame,
	shieldFill: Frame,
	cdFill: Frame,
	cdStroke: UIStroke,
	nameLabel: TextLabel,
	hpLabel: TextLabel,
}

--- Design at scale = 1 for the HP group (title, bars, text, padding).
local HP_BASE = {
	padX = 6,
	padY = 4,
	vlistGap = 6,
	elementGap = 2,
	titleH = 14,
	titleText = 12,
	hpBarH = 12,
	shieldH = 5,
	numsH = 12,
	numsText = 10,
	hpStroke = 1,
	cornerPx = 4,
}

--- Design at scale = 1 for the wheel group (disk + label + stroke weights).
local WHEEL_BASE = {
	wheel = 44,
	ringInset = 4,
	atkText = 10,
	fillW = 0.85,
	fillH = 0.85,
	bottomInset = 2,
	cdStrokeIdle = 1.5,
	cdStrokeReady = 2.5,
	edgeInset = 4,
}

type Layout = {
	hpS: number,
	whS: number,
	bbWidth: number,
	padX: number,
	padY: number,
	vlistGap: number,
	g: number,
	titleH: number,
	titleText: number,
	hpBarH: number,
	shieldH: number,
	numsH: number,
	numsText: number,
	hpStrokeT: number,
	cornerPx: number,
	wheel: number,
	ringInset: number,
	atkText: number,
	fillW: number,
	fillH: number,
	bottomInset: number,
	cdStrokeIdle: number,
	cdStrokeReady: number,
	edgeInset: number,
}

local function px(scale: number, n: number): number
	return math.max(1, math.floor(n * scale + 0.5))
end

local function layoutScaled(): Layout
	local hpS = math.clamp(Config.MONSTER_HUD_HP_GROUP_SCALE, 0.25, 4)
	local whS = math.clamp(Config.MONSTER_HUD_WHEEL_GROUP_SCALE, 0.25, 4)
	local H = HP_BASE
	local W = WHEEL_BASE
	local gapBlend = (hpS + whS) * 0.5
	return {
		hpS = hpS,
		whS = whS,
		bbWidth = px(hpS, Config.MONSTER_HUD_BASE_WIDTH),
		padX = px(hpS, H.padX),
		padY = px(hpS, H.padY),
		vlistGap = math.max(1, math.floor(H.vlistGap * gapBlend + 0.5)),
		g = px(hpS, H.elementGap),
		titleH = px(hpS, H.titleH),
		titleText = px(hpS, H.titleText),
		hpBarH = px(hpS, H.hpBarH),
		shieldH = px(hpS, H.shieldH),
		numsH = px(hpS, H.numsH),
		numsText = px(hpS, H.numsText),
		hpStrokeT = math.max(1, px(hpS, H.hpStroke)),
		cornerPx = math.max(1, px(hpS, H.cornerPx)),
		wheel = px(whS, W.wheel),
		ringInset = math.max(1, px(whS, W.ringInset)),
		atkText = px(whS, W.atkText),
		fillW = W.fillW,
		fillH = W.fillH,
		bottomInset = px(whS, W.bottomInset),
		cdStrokeIdle = math.max(1, px(whS, W.cdStrokeIdle)),
		cdStrokeReady = math.max(1, px(whS, W.cdStrokeReady)),
		edgeInset = px(whS, W.edgeInset),
	}
end

local function hpBlockHeightPx(L: Layout): number
	return L.titleH + L.g + L.hpBarH + L.g + L.shieldH + L.g + L.numsH
end

local function billboardHeightPx(L: Layout): number
	local o = Config.MONSTER_HUD_HEIGHT_OVERRIDE
	if typeof(o) == "number" and o > 0 then
		return math.floor(o)
	end
	local cdRowH = L.wheel
	return L.padY * 2 + L.vlistGap + hpBlockHeightPx(L) + cdRowH
end

local refsByTargetId: { [string]: HudRefs } = {}
local renderConn: RBXScriptConnection? = nil
local warnedNoMonsterTag = false
local lastLayoutHpS: number? = nil
local lastLayoutWhS: number? = nil

local function destroyRefs()
	for _, r in refsByTargetId do
		r.billboard:Destroy()
	end
	refsByTargetId = {}
	lastLayoutHpS = nil
	lastLayoutWhS = nil
end

local function buildHud(adornee: BasePart, L: Layout): HudRefs?
	local bb = Instance.new("BillboardGui")
	bb.Name = "MonsterBattleWorldHud"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = Config.MONSTER_HUD_MAX_DISTANCE
	bb.Size = UDim2.fromOffset(L.bbWidth, billboardHeightPx(L))
	bb.StudsOffset = Vector3.new(0, Config.MONSTER_HUD_STUDS_OFFSET_Y, 0)
	bb.Adornee = adornee
	bb.Parent = adornee

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = bb

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, L.padX)
	pad.PaddingRight = UDim.new(0, L.padX)
	pad.PaddingTop = UDim.new(0, L.padY)
	pad.PaddingBottom = UDim.new(0, L.padY)
	pad.Parent = root

	local vlist = Instance.new("UIListLayout")
	vlist.FillDirection = Enum.FillDirection.Vertical
	vlist.HorizontalAlignment = Enum.HorizontalAlignment.Center
	vlist.VerticalAlignment = Enum.VerticalAlignment.Top
	vlist.Padding = UDim.new(0, L.vlistGap)
	vlist.SortOrder = Enum.SortOrder.LayoutOrder
	vlist.Parent = root

	local hpBlock = Instance.new("Frame")
	hpBlock.Name = "HpBlock"
	hpBlock.Size = UDim2.new(1, 0, 0, hpBlockHeightPx(L))
	hpBlock.BackgroundTransparency = 1
	hpBlock.BorderSizePixel = 0
	hpBlock.LayoutOrder = 1
	hpBlock.Parent = root

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0, L.titleH)
	title.Position = UDim2.fromOffset(0, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = L.titleText
	title.TextColor3 = Color3.fromRGB(255, 250, 245)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Text = ""
	title.Parent = hpBlock

	local yAfterTitle = L.titleH + L.g
	local hpBg = Instance.new("Frame")
	hpBg.Name = "HpBg"
	hpBg.Size = UDim2.new(1, 0, 0, L.hpBarH)
	hpBg.Position = UDim2.new(0, 0, 0, yAfterTitle)
	hpBg.BackgroundColor3 = Color3.fromRGB(22, 18, 20)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = hpBlock
	local hpBgCorner = Instance.new("UICorner")
	hpBgCorner.CornerRadius = UDim.new(0, L.cornerPx)
	hpBgCorner.Parent = hpBg
	local hpStroke = Instance.new("UIStroke")
	hpStroke.Color = Color3.fromRGB(50, 45, 48)
	hpStroke.Thickness = L.hpStrokeT
	hpStroke.Transparency = 0.3
	hpStroke.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(230, 70, 78)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg
	local hpFillCorner = Instance.new("UICorner")
	hpFillCorner.CornerRadius = UDim.new(0, L.cornerPx)
	hpFillCorner.Parent = hpFill

	local yAfterHp = yAfterTitle + L.hpBarH + L.g
	local shBg = Instance.new("Frame")
	shBg.Name = "ShieldBg"
	shBg.Size = UDim2.new(1, 0, 0, L.shieldH)
	shBg.Position = UDim2.new(0, 0, 0, yAfterHp)
	shBg.BackgroundColor3 = Color3.fromRGB(32, 36, 44)
	shBg.BorderSizePixel = 0
	shBg.Parent = hpBlock
	local shBgCorner = Instance.new("UICorner")
	shBgCorner.CornerRadius = UDim.new(1, 0)
	shBgCorner.Parent = shBg

	local shFill = Instance.new("Frame")
	shFill.Name = "ShieldFill"
	shFill.Size = UDim2.new(0, 0, 1, 0)
	shFill.BackgroundColor3 = Color3.fromRGB(120, 190, 255)
	shFill.BorderSizePixel = 0
	shFill.Parent = shBg
	local shFillCorner = Instance.new("UICorner")
	shFillCorner.CornerRadius = UDim.new(1, 0)
	shFillCorner.Parent = shFill

	local yAfterShield = yAfterHp + L.shieldH + L.g
	local hpNums = Instance.new("TextLabel")
	hpNums.Name = "HpNums"
	hpNums.Size = UDim2.new(1, 0, 0, L.numsH)
	hpNums.Position = UDim2.new(0, 0, 0, yAfterShield)
	hpNums.BackgroundTransparency = 1
	hpNums.Font = Enum.Font.GothamMedium
	hpNums.TextSize = L.numsText
	hpNums.TextColor3 = Color3.fromRGB(210, 215, 225)
	hpNums.TextXAlignment = Enum.TextXAlignment.Left
	hpNums.Parent = hpBlock

	local wheel = L.wheel
	local ringPx = math.max(8, wheel - 2 * L.ringInset)
	local cdRow = Instance.new("Frame")
	cdRow.Name = "CooldownRow"
	cdRow.Size = UDim2.new(1, 0, 0, wheel)
	cdRow.BackgroundTransparency = 1
	cdRow.BorderSizePixel = 0
	cdRow.ClipsDescendants = false
	cdRow.LayoutOrder = 2
	cdRow.Parent = root

	local cdHost = Instance.new("Frame")
	cdHost.Name = "Cooldown"
	cdHost.AnchorPoint = Vector2.new(1, 0.5)
	cdHost.Position = UDim2.new(1, -L.edgeInset, 0.5, 0)
	cdHost.Size = UDim2.fromOffset(wheel, wheel)
	cdHost.BackgroundTransparency = 1
	cdHost.BorderSizePixel = 0
	cdHost.Parent = cdRow

	local cdRing = Instance.new("Frame")
	cdRing.Name = "CdRing"
	cdRing.AnchorPoint = Vector2.new(0.5, 0.5)
	cdRing.Position = UDim2.new(0.5, 0, 0.5, 0)
	cdRing.Size = UDim2.fromOffset(ringPx, ringPx)
	cdRing.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
	cdRing.BackgroundTransparency = 0.2
	cdRing.BorderSizePixel = 0
	cdRing.Parent = cdHost
	local cdRingCorner = Instance.new("UICorner")
	cdRingCorner.CornerRadius = UDim.new(1, 0)
	cdRingCorner.Parent = cdRing

	local cdStroke = Instance.new("UIStroke")
	cdStroke.Name = "CdRingStroke"
	cdStroke.Color = Color3.fromRGB(80, 88, 102)
	cdStroke.Thickness = L.cdStrokeIdle
	cdStroke.Transparency = 0.35
	cdStroke.Parent = cdRing

	local cdFill = Instance.new("Frame")
	cdFill.Name = "CdFill"
	cdFill.AnchorPoint = Vector2.new(0.5, 1)
	cdFill.Position = UDim2.new(0.5, 0, 1, -L.bottomInset)
	cdFill.Size = UDim2.new(L.fillW, 0, 0, 0)
	cdFill.BackgroundColor3 = Color3.fromRGB(120, 180, 220)
	cdFill.BorderSizePixel = 0
	cdFill.Parent = cdRing
	local cdFillCorner = Instance.new("UICorner")
	cdFillCorner.CornerRadius = UDim.new(1, 0)
	cdFillCorner.Parent = cdFill

	local cdHint = Instance.new("TextLabel")
	cdHint.Name = "CdHint"
	cdHint.AnchorPoint = Vector2.new(0.5, 0.5)
	cdHint.Position = UDim2.fromScale(0.5, 0.5)
	cdHint.Size = UDim2.fromScale(0.7, 0.35)
	cdHint.BackgroundTransparency = 1
	cdHint.Font = Enum.Font.GothamBold
	cdHint.TextSize = L.atkText
	cdHint.TextColor3 = Color3.fromRGB(255, 248, 235)
	cdHint.Text = "ATK"
	cdHint.ZIndex = 2
	cdHint.Parent = cdRing

	return {
		billboard = bb,
		hpBlock = hpBlock,
		hpFill = hpFill,
		shieldFill = shFill,
		cdFill = cdFill,
		cdStroke = cdStroke,
		nameLabel = title,
		hpLabel = hpNums,
	}
end

local function tickHud()
	local view = HandSessionStore.getBattleView()
	local rows = view.enemies
	if #rows == 0 and view.monsterPreview then
		rows = { view.monsterPreview }
	end
	if #rows == 0 then
		warnedNoMonsterTag = false
		destroyRefs()
		return
	end

	local L = layoutScaled()

	local fullHudH = billboardHeightPx(L)

	local hostCount = #MonsterEncounterHost.collectTaggedHosts()
	if hostCount == 0 and not warnedNoMonsterTag then
		warnedNoMonsterTag = true
		warn(
			"[MonsterWorldHud] No `monster` tag found. Tag your encounter **Part or Model** with CollectionService tag **monster** (a lone block with no Model parent is OK)."
		)
	end

	local live: { [string]: boolean } = {}
	local matchedAny = false
	for _, row in rows do
		local host = MonsterEncounterHost.findMatchingHost({
			monsterId = row.monsterId,
			battleTargetId = row.battleTargetId,
			battleSessionId = view.battleSessionId,
		})
		if host then
			local part = MonsterEncounterHost.getMonsterHudAdornee(host)
			if part then
				matchedAny = true
				local targetId = row.battleTargetId
				live[targetId] = true
				local r = refsByTargetId[targetId]
				local needRebuild = not r
					or r.billboard.Adornee ~= part
					or lastLayoutHpS ~= L.hpS
					or lastLayoutWhS ~= L.whS
				if needRebuild then
					if r then
						r.billboard:Destroy()
					end
					local built = buildHud(part, L)
					if built then
						refsByTargetId[targetId] = built
						r = built
					else
						refsByTargetId[targetId] = nil
						r = nil
					end
				end
				if r then
					r.hpBlock.Visible = true
					r.billboard.Size = UDim2.fromOffset(L.bbWidth, fullHudH)

					r.nameLabel.Text = row.displayName
					local hpRatio = if row.hpMax > 0 then math.clamp(row.hpCurrent / row.hpMax, 0, 1) else 0
					r.hpFill.Size = UDim2.new(hpRatio, 0, 1, 0)

					local shMax = row.shieldMax or 0
					if shMax > 0 then
						r.shieldFill.Visible = true
						r.shieldFill.Parent.Visible = true
						local sr = math.clamp((row.shieldCurrent or 0) / shMax, 0, 1)
						r.shieldFill.Size = UDim2.new(sr, 0, 1, 0)
					else
						r.shieldFill.Visible = false
						r.shieldFill.Parent.Visible = false
					end

					if shMax > 0 then
						r.hpLabel.Text = string.format("HP %d/%d  SH %d/%d", row.hpCurrent, row.hpMax, row.shieldCurrent or 0, shMax)
					else
						r.hpLabel.Text = string.format("HP %d/%d", row.hpCurrent, row.hpMax)
					end

					local now = Workspace:GetServerTimeNow()
					local cd = math.max(0.05, row.actionCooldownSec)
					local remaining = math.max(0, row.nextActionServerTime - now)
					local elapsed01 = 1 - math.clamp(remaining / cd, 0, 1)
					local ready = remaining <= 1e-3

					r.cdFill.Size = UDim2.new(L.fillW, 0, elapsed01 * L.fillH, 0)
					r.cdFill.BackgroundColor3 = if ready
						then Color3.fromRGB(255, 210, 120)
						else Color3.fromRGB(120, 180, 220)
					r.cdStroke.Color = if ready then Color3.fromRGB(255, 230, 140) else Color3.fromRGB(80, 88, 102)
					r.cdStroke.Thickness = if ready then L.cdStrokeReady else L.cdStrokeIdle
					r.cdStroke.Transparency = if ready then 0 else 0.35
				end
			end
		end
	end

	for targetId, r in refsByTargetId do
		if not live[targetId] then
			r.billboard:Destroy()
			refsByTargetId[targetId] = nil
		end
	end

	if not matchedAny and hostCount > 0 then
		destroyRefs()
		return
	end

	if lastLayoutHpS ~= L.hpS or lastLayoutWhS ~= L.whS then
		lastLayoutHpS = nil
		lastLayoutWhS = nil
	end
	lastLayoutHpS = L.hpS
	lastLayoutWhS = L.whS
end

local function start()
	if renderConn then
		return
	end
	renderConn = RunService.RenderStepped:Connect(function()
		tickHud()
	end)
end

local function stop()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	destroyRefs()
end

return {
	start = start,
	stop = stop,
}
