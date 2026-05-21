--[[
	HudZone_TopBar → generators + encounter context;
	HudZone_MainParty (`Main GUi`) → player cluster column: **`BattleEnergyCluster`** + stacked summon HP strips (roster-matched);
	deck zones bottom L/R. All coords are **`REFERENCE_*` design px** inside **`HudBattleDesignCanvas`** (`HandApp`); scaling is applied **once** on that canvas parent.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Constants = require(script.Parent:WaitForChild("Constants"))
local BattleEnergyCluster = require(script.Parent:WaitForChild("BattleEnergyCluster"))
local HpBar = require(script.Parent:WaitForChild("HpBar"))
local SummonL = require(script.Parent:WaitForChild("layout"):WaitForChild("SummonStripLayout"))
local SummonCfg = require(script.Parent:WaitForChild("config"):WaitForChild("SummonHudConfig"))

export type WheelEntry = {
	generatorId: string,
	label: string,
	progress01: number,
	ready: boolean,
}

--- Matches `HandSessionStore.SummonPreviewView` fields needed for HUD (avoid requiring the store module).
export type SummonHudRow = {
	summonEntityId: string,
	summonDefId: string,
	label: string,
	hpCurrent: number,
	hpMax: number,
}

export type ChromeProps = {
	energyCurrent: number,
	energyMax: number,
	nextEnergyServerTime: number,
	regenPeriod: number,
	playsCurrent: number,
	playsMax: number,
	handCount: number,
	handMax: number,
	playerHpCurrent: number,
	playerHpMax: number,
	wheels: { WheelEntry }?,
	monsterPreview: {
		battleTargetId: string,
		displayName: string,
		hpCurrent: number,
		hpMax: number,
		shieldCurrent: number,
		shieldMax: number,
	}?,
	rewardPreview: {
		goldGainMul: number,
		expGainMul: number,
	}?,
	spellCooldowns: { { spellId: string, cooldownEndsAtServerTime: number } }?,
	reinforcementCount: number?,
	--- When empty, summon strips stay hidden (player-only combat).
	summons: { SummonHudRow }?,
	--- Slot order for Summon1–3; matched against runtime `summons` by `summonDefId`.
	rosterSummonDefIds: { string }?,
	activeSummonEntityId: string?,
	--- No **active `battleSessionId`**: party panel + player HP only (world default HUD).
	worldPartyHud: boolean?,
	--- Screen top-left safe area (**Roblox logo / menu / chat**) → design px under the root HUD `UIScale` (`viewportInset / uiScale`).
	mainPartyInsetDesignPx: Vector2?,
}

local SUMMON_HP_TRACK = SummonCfg.Colors.HpTrack
local SUMMON_HP_BG = SummonCfg.Colors.HpBg

--- `tools/studio/Temp/Temp.md` — summon row uses **SummonBodyUI** (not PlayerBodyUI): portrait + small orb + HP; sizes differ from player cluster.
local SUMMON_PROFILE_PLACEHOLDER = SummonCfg.Assets.ProfilePlaceholder

local PARTY_BAR_HP_BG = Color3.fromRGB(42, 8, 10)
local PARTY_BAR_HP_FILL = Color3.fromRGB(220, 54, 62)

--- Resolve roster slot → runtime summon row (`summonDefId`); fallback to array index when roster is unused.
local function summonRowForSlot(
	slotIndex: number,
	summons: { SummonHudRow },
	rosterSummonDefIds: { string }?,
	activeSummonEntityId: string?
): SummonHudRow?
	if #summons == 0 then
		return nil
	end
	local roster = rosterSummonDefIds
	if roster and roster[slotIndex] ~= nil and roster[slotIndex] ~= "" then
		local defId = roster[slotIndex]
		local activePick: SummonHudRow? = nil
		local firstPick: SummonHudRow? = nil
		for _, s in summons do
			if s.summonDefId == defId then
				if activeSummonEntityId and s.summonEntityId == activeSummonEntityId then
					activePick = s
					break
				end
				if not firstPick then
					firstPick = s
				end
			end
		end
		-- Preserve roster slot order; do not jump the active duplicate to this slot.
		return firstPick or activePick
	end
	return summons[slotIndex]
end

local function digitCount(n: number): number
	local i = math.max(0, math.floor(n + 0.5))
	if i == 0 then
		return 1
	end
	return #tostring(i)
end

local function paddedHpText(currentHp: number, maxHpRaw: number): string
	local maxHp = math.max(1, math.floor(maxHpRaw + 0.5))
	local cur = math.clamp(math.floor(currentHp + 0.5), 0, maxHp)
	local w = digitCount(maxHp)
	return string.format("%" .. tostring(w) .. "d/%" .. tostring(w) .. "d", cur, maxHp)
end

--- Summon strip under the player cluster (**`UIListLayout`**); layout from Studio scrape `Summon1` → **SummonBodyUI** in `tools/studio/Temp/Temp.md`.
local function summonHpStripStacked(props: {
	slotIndex: number,
	layoutOrder: number,
	row: SummonHudRow?,
	activeSummonEntityId: string?,
	--- Parent sets true only when **`activeSummonEntityId`** references a summon row visible in this HUD (avoids dimming everyone on mismatch).
	dimInactiveSummonHpBars: boolean?,
})
	local visible = props.row ~= nil
	local row = props.row
	local hpFrac = 0
	local hpText = ""
	local title = ""
	local isActive = false
	if row then
		local hpMax = math.max(row.hpMax, 1)
		hpFrac = math.clamp(row.hpCurrent / hpMax, 0, 1)
		hpText = paddedHpText(row.hpCurrent, row.hpMax)
		title = row.label
		if props.activeSummonEntityId and row.summonEntityId == props.activeSummonEntityId then
			isActive = true
		end
	end

	local inactiveDimTransparency = (props.dimInactiveSummonHpBars == true) and visible and not isActive
	local hpBarBgTransparency =
		if inactiveDimTransparency then SummonCfg.Numbers.InactiveDimHpBgTransparency else 0
	local hpBarFillTransparency =
		if inactiveDimTransparency then SummonCfg.Numbers.InactiveDimHpFillTransparency else 0

	--- Inner layout UDim2 from Temp.md (`SummonBodyUI`). HP numbers shown **once**, centered **on** the bar (scraped top ``HP label`` overlapped summon name → read as duplicate).
	local summonBodyChildren: { [string]: any } = {
		SummonName = React.createElement("TextLabel", {
			Name = "SummonName",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = SummonL.SummonName.Position,
			Size = SummonL.SummonName.Size,
			Font = SummonCfg.Text.SummonName.Font,
			Text = if visible then string.sub(title, 1, SummonCfg.Text.SummonName.MaxChars) else "",
			TextColor3 = SummonCfg.Text.SummonName.Color3,
			TextScaled = true,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextStrokeTransparency = SummonCfg.Text.SummonName.StrokeTransparency,
			ZIndex = 2,
			Visible = visible and #title > 0,
		}),
		HP = React.createElement(HpBar, {
			name = "HP",
			position = SummonL.HpBar.Position,
			size = SummonL.HpBar.Size,
			zIndex = 1,
			backgroundColor3 = SUMMON_HP_BG,
			backgroundTransparency = hpBarBgTransparency,
			fillColor3 = SUMMON_HP_TRACK,
			fillTransparency = hpBarFillTransparency,
			fillFraction = hpFrac,
			children = {
				HpOverlay = React.createElement("TextLabel", {
					Name = "HpOverlay",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(0, 0),
					Size = UDim2.fromScale(1, 1),
					Font = Enum.Font.Code,
					Text = if visible then hpText else "",
					TextColor3 = SummonCfg.Text.HpOverlay.Color3,
					TextSize = SummonCfg.Text.HpOverlay.Size,
					TextScaled = true,
					TextWrapped = false,
					TextTruncate = Enum.TextTruncate.None,
					TextStrokeColor3 = SummonCfg.Text.HpOverlay.StrokeColor3,
					TextStrokeTransparency = SummonCfg.Text.HpOverlay.StrokeTransparency,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					ZIndex = 2,
				}),
			},
		}),
		Profile = React.createElement("Frame", {
			Name = "Profile",
			BackgroundColor3 = Color3.fromRGB(255, 0, 4),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Position = SummonL.Profile.Position,
			Size = SummonL.Profile.Size,
			ZIndex = 2,
			ClipsDescendants = false,
			Visible = visible,
		}, {
			ImageLabel = React.createElement("ImageLabel", {
				Name = "Portrait",
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Position = SummonL.Portrait.Position,
				Size = SummonL.Portrait.Size,
				Image = SUMMON_PROFILE_PLACEHOLDER,
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 1,
			}),
			Orb = React.createElement("ImageLabel", {
				Name = "Orb",
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Position = SummonL.Orb.Position,
				Size = SummonL.Orb.Size,
				Image = SUMMON_PROFILE_PLACEHOLDER,
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 1,
			}),
		}),
	}
	if isActive and visible then
		summonBodyChildren.ActiveStroke = React.createElement("UIStroke", {
			Color = Color3.fromRGB(255, 230, 140),
			Thickness = 2,
			Transparency = 0.15,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		})
	end

	return React.createElement("Frame", {
		Name = "SummonStack" .. props.slotIndex,
		LayoutOrder = props.layoutOrder,
		Visible = visible,
		Size = UDim2.new(0, Constants.HUD_SUMMON_SLOT_W, 0, Constants.HUD_SUMMON_SLOT_H),
		BackgroundColor3 = Color3.fromRGB(170, 0, 0),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 1,
		ClipsDescendants = false,
	}, {
		SummonBodyUI = React.createElement("Frame", {
			Name = "SummonBodyUI",
			Position = SummonL.SummonBodyUI.Position,
			Size = SummonL.SummonBodyUI.Size,
			BackgroundColor3 = Color3.fromRGB(255, 169, 140),
			BorderSizePixel = 0,
			ZIndex = 1,
			ClipsDescendants = false,
		}, summonBodyChildren),
	})
end

--- Smooth fill between server snapshots so the draw-cycle wheel reads as a continuous cooldown.
local function GeneratorWheelSlot(props: { w: WheelEntry, order: number })
	local w = props.w
	local targetRef = React.useRef(w.progress01)
	targetRef.current = w.progress01
	local curRef = React.useRef(math.clamp(w.progress01, 0, 1))
	local _, setAnim = React.useState(0)

	React.useEffect(function()
		local conn = RunService.RenderStepped:Connect(function(dt)
			local tgt = math.clamp(targetRef.current, 0, 1)
			local c0 = curRef.current
			local c = c0 + (tgt - c0) * math.clamp(dt * 14, 0, 1)
			if math.abs(c - tgt) < 0.002 then
				c = tgt
			end
			curRef.current = c
			if math.abs(c - c0) > 1e-5 or math.abs(tgt - c0) > 1e-5 then
				setAnim(function(n)
					return n + 1
				end)
			end
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	local fill = math.clamp(curRef.current, 0, 1)
	local readyGlow = w.ready
	return React.createElement("Frame", {
		Name = "Wheel_" .. w.generatorId,
		LayoutOrder = props.order,
		Size = UDim2.fromOffset(44, 52),
		BackgroundTransparency = 1,
	}, {
		Ring = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(36, 36),
			BackgroundColor3 = Color3.fromRGB(36, 40, 48),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.2,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Stroke = React.createElement("UIStroke", {
				Color = if readyGlow then Color3.fromRGB(255, 230, 140) else Color3.fromRGB(80, 88, 102),
				Thickness = if readyGlow then 2.5 else 1.5,
				Transparency = if readyGlow then 0 else 0.35,
			}),
			Fill = React.createElement("Frame", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -2),
				Size = UDim2.new(0.85, 0, fill * 0.85, 0),
				BackgroundColor3 = if readyGlow then Color3.fromRGB(255, 210, 120) else Color3.fromRGB(120, 180, 220),
				BorderSizePixel = 0,
			}, {
				FC = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			}),
		}),
		Caption = React.createElement("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = Color3.fromRGB(220, 224, 232),
			Text = string.sub(w.label, 1, 5),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	})
end

local function deckBookWithLimit(props: { handCount: number, handMax: number })
	local limitText = string.format("%d/%d", props.handCount, props.handMax)
	return React.createElement("Frame", {
		Name = "DeckBook",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.fromOffset(Constants.DECK_BOOK_WIDTH, Constants.DECK_BOOK_HEIGHT),
		BackgroundColor3 = Color3.fromRGB(38, 30, 28),
		BorderSizePixel = 0,
		Rotation = Constants.DECK_BOOK_ROTATION,
		ZIndex = 1,
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 5) }),
		Stroke = React.createElement("UIStroke", {
			Color = Color3.fromRGB(18, 14, 12),
			Thickness = 2,
			Transparency = 0.2,
		}),
		Spine = React.createElement("Frame", {
			Size = UDim2.new(0, 6, 1, -10),
			Position = UDim2.new(0, 4, 0, 5),
			BackgroundColor3 = Color3.fromRGB(22, 18, 16),
			BorderSizePixel = 0,
		}, {
			SC = React.createElement("UICorner", { CornerRadius = UDim.new(0, 2) }),
		}),
		Emblem = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.55),
			Position = UDim2.fromScale(0.58, 0.55),
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = Color3.fromRGB(28, 52, 36),
			BorderSizePixel = 0,
		}, {
			EC = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			SkullDot = React.createElement("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(8, 8),
				BackgroundColor3 = Color3.fromRGB(200, 220, 200),
				BorderSizePixel = 0,
			}, {
				MC = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			}),
		}),
		LimitOverlay = React.createElement("TextLabel", {
			Name = "HandLimit",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.52, 0.38),
			Size = UDim2.new(1, -8, 0, 28),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Font = Enum.Font.GothamBlack,
			TextSize = 18,
			TextColor3 = Color3.fromRGB(255, 255, 255),
			Text = limitText,
			ZIndex = 3,
		}, {
			OC = React.createElement("UICorner", { CornerRadius = UDim.new(0, 4) }),
		}),
	})
end

local function bottomPartyHealthSlot(props: {
	layoutOrder: number,
	label: string,
	hpCurrent: number,
	hpMax: number,
	isActive: boolean?,
	isPlayer: boolean?,
})
	local hpMax = math.max(1, props.hpMax)
	local hpCur = math.max(0, props.hpCurrent)
	local hpFrac = math.clamp(hpCur / hpMax, 0, 1)
	local hpText = paddedHpText(hpCur, hpMax)
	local rowLabel = if props.isPlayer == true then "Player" else props.label
	local bgColor = if props.isActive == true then Color3.fromRGB(54, 62, 80) else Color3.fromRGB(34, 36, 46)
	local strokeColor = if props.isActive == true then Color3.fromRGB(255, 214, 138) else Color3.fromRGB(86, 92, 110)

	return React.createElement("Frame", {
		Name = "PartyHealthSlot_" .. tostring(props.layoutOrder),
		LayoutOrder = props.layoutOrder,
		Size = UDim2.fromOffset(256, 46),
		BackgroundColor3 = bgColor,
		BorderSizePixel = 0,
		ZIndex = 8,
	}, {
		Corner = React.createElement("UICorner", {
			CornerRadius = UDim.new(0, 10),
		}),
		Stroke = React.createElement("UIStroke", {
			Color = strokeColor,
			Thickness = if props.isActive == true then 2 else 1.5,
			Transparency = if props.isActive == true then 0.05 else 0.35,
		}),
		NameLabel = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.fromOffset(150, 16),
			Font = Enum.Font.GothamBold,
			TextScaled = true,
			TextColor3 = Color3.fromRGB(236, 238, 246),
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = rowLabel,
			TextTruncate = Enum.TextTruncate.None,
			ZIndex = 9,
		}),
		HpText = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 4),
			Size = UDim2.fromOffset(88, 16),
			Font = Enum.Font.Code,
			TextSize = 12,
			TextScaled = true,
			TextColor3 = Color3.fromRGB(255, 255, 255),
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = hpText,
			ZIndex = 9,
		}),
		Hp = React.createElement(HpBar, {
			name = "PartyBottomHp",
			position = UDim2.fromOffset(10, 24),
			size = UDim2.fromOffset(236, 14),
			zIndex = 8,
			backgroundColor3 = PARTY_BAR_HP_BG,
			fillColor3 = PARTY_BAR_HP_FILL,
			fillFraction = hpFrac,
		}),
	})
end

local function HandChrome(props: ChromeProps)
	local wheels = props.wheels or {}
	local _, setCdPulse = React.useState(0)
	React.useEffect(function()
		local sc = props.spellCooldowns
		if not sc or #sc == 0 then
			return function() end
		end
		local acc = 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			acc += dt
			if acc >= 0.1 then
				acc = 0
				setCdPulse(function(p)
					return p + 1
				end)
			end
		end)
		return function()
			conn:Disconnect()
		end
	end, { props.spellCooldowns })
	local now = Workspace:GetServerTimeNow()

	local mp = props.monsterPreview
	--- Enemy HP / shield: world `MonsterWorldHud` above each mob (hover on desktop); keep only identity + meta here.
	local encounterText = ""
	if mp then
		encounterText = mp.displayName
	end
	if props.reinforcementCount and props.reinforcementCount > 0 then
		encounterText = encounterText .. string.format("  +%d reinforcements", props.reinforcementCount)
	end

	local rp = props.rewardPreview
	local rewardText = ""
	if rp then
		rewardText = string.format("Gold ×%.2f  XP ×%.2f", rp.goldGainMul, rp.expGainMul)
	end

	local spellText = ""
	local sc = props.spellCooldowns
	if sc and #sc > 0 then
		local parts: { string } = {}
		for _, row in sc do
			local left = math.max(0, row.cooldownEndsAtServerTime - now)
			table.insert(parts, string.format("%s %.1fs", row.spellId, left))
		end
		spellText = table.concat(parts, "  ")
	end

	local wheelChildren: { [string]: any } = {
		L = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for i, w in wheels do
		wheelChildren["W" .. i] = React.createElement(GeneratorWheelSlot, {
			key = w.generatorId,
			w = w,
			order = i,
		})
	end

	local summonRows = props.summons or {}
	local rosterIds = props.rosterSummonDefIds
	local activeSummonId = props.activeSummonEntityId
	local summonSlot1 = summonRowForSlot(1, summonRows, rosterIds, activeSummonId)
	local summonSlot2 = summonRowForSlot(2, summonRows, rosterIds, activeSummonId)
	local summonSlot3 = summonRowForSlot(3, summonRows, rosterIds, activeSummonId)

	local dimInactiveSummonHpBars = false
	if activeSummonId and activeSummonId ~= "" then
		dimInactiveSummonHpBars = (summonSlot1 and summonSlot1.summonEntityId == activeSummonId)
			or (summonSlot2 and summonSlot2.summonEntityId == activeSummonId)
			or (summonSlot3 and summonSlot3.summonEntityId == activeSummonId)
	end

	local worldPartyHud = props.worldPartyHud == true
	local mainPartyInset = props.mainPartyInsetDesignPx or Vector2.zero

	local topBarW = math.min(
		Constants.REFERENCE_WIDTH - Constants.HUD_SIDE_INSET * 2,
		math.max(Constants.HUD_TOP_CLUSTER_W, math.max(200, #wheels * 54 + 96))
	)

	local bottomPartyChildren: { [string]: any } = {
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		Player = bottomPartyHealthSlot({
			layoutOrder = 1,
			label = "Player",
			hpCurrent = props.playerHpCurrent,
			hpMax = props.playerHpMax,
			isActive = true,
			isPlayer = true,
		}),
	}
	local activeSummonRow: SummonHudRow? = nil
	if activeSummonId and activeSummonId ~= "" then
		local slots = { summonSlot1, summonSlot2, summonSlot3 }
		for _, row in slots do
			if row and row.summonEntityId == activeSummonId then
				activeSummonRow = row
				break
			end
		end
	end
	if activeSummonRow then
		bottomPartyChildren.ActiveSummon = bottomPartyHealthSlot({
			layoutOrder = 2,
			label = activeSummonRow.label,
			hpCurrent = activeSummonRow.hpCurrent,
			hpMax = activeSummonRow.hpMax,
			isActive = true,
		})
	end

	return React.createElement("Frame", {
		Name = "HandChrome",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		HudZone_TopBar = React.createElement("Frame", {
			Name = "HudZone_TopBar",
			Visible = not worldPartyHud,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.new(0, topBarW, 0, Constants.HUD_TOP_CLUSTER_HEIGHT),
			BackgroundTransparency = 1,
			ZIndex = 6,
		}, {
			TopVL = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Top,
				Padding = UDim.new(0, 4),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			TopBar_PartyStrip = React.createElement("Frame", {
				Name = "TopBar_PartyStrip",
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundTransparency = 1,
			}),
			TopBar_GeneratorHost = React.createElement("Frame", {
				Name = "TopBar_GeneratorHost",
				LayoutOrder = 2,
				Size = UDim2.new(1, 0, 0, 54),
				BackgroundTransparency = 1,
			}, {
				GeneratorRow = React.createElement("Frame", {
					Name = "TopBar_GeneratorWheels",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 0),
					Size = UDim2.new(0, math.max(160, #wheels * 54), 0, 52),
					BackgroundTransparency = 1,
					ZIndex = 6,
				}, wheelChildren),
			}),
			TopBar_EncounterContext = React.createElement("Frame", {
				Name = "TopBar_EncounterContext",
				LayoutOrder = 3,
				Size = UDim2.new(1, -16, 0, 52),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 6,
			}, {
				Layout = React.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 2),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Encounter = React.createElement("TextLabel", {
					LayoutOrder = 1,
					Size = UDim2.new(1, 0, 0, 14),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBold,
					TextSize = 12,
					TextColor3 = Color3.fromRGB(238, 240, 245),
					Text = encounterText,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
				Reward = React.createElement("TextLabel", {
					LayoutOrder = 2,
					Size = UDim2.new(1, 0, 0, 12),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamMedium,
					TextSize = 11,
					TextColor3 = Color3.fromRGB(180, 200, 230),
					Text = rewardText,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
				Spells = React.createElement("TextLabel", {
					LayoutOrder = 3,
					Size = UDim2.new(1, 0, 0, 12),
					BackgroundTransparency = 1,
					Font = Enum.Font.Code,
					TextSize = 10,
					TextColor3 = Color3.fromRGB(160, 210, 180),
					Text = spellText,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
			}),
		}),

		HudZone_MainParty = React.createElement("Frame", {
			Name = "Main GUi",
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(
				0,
				Constants.HUD_MAIN_PARTY_POS_X + mainPartyInset.X,
				0,
				Constants.HUD_MAIN_PARTY_POS_Y + mainPartyInset.Y
			),
			Size = UDim2.new(0, Constants.HUD_MAIN_PARTY_W, 0, Constants.HUD_MAIN_PARTY_H),
			BackgroundTransparency = 1,
			ZIndex = 5,
			ClipsDescendants = false,
		}, {
			PlayerMount = React.createElement("Frame", {
				Name = "PlayerMountColumn",
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.fromOffset(Constants.HUD_MAIN_PARTY_PLAYER_POS_X, Constants.HUD_MAIN_PARTY_PLAYER_POS_Y),
				Size = UDim2.fromOffset(Constants.HUD_PLAYER_CLUSTER_W, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				ClipsDescendants = false,
			}, {
				ColumnLayout = React.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Left,
					VerticalAlignment = Enum.VerticalAlignment.Top,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, SummonCfg.Stack.PaddingPx),
				}),
				PlayerCluster = React.createElement(BattleEnergyCluster, {
					LayoutOrder = 1,
					energyCurrent = props.energyCurrent,
					energyMax = props.energyMax,
					nextEnergyServerTime = props.nextEnergyServerTime,
					regenPeriod = props.regenPeriod,
					playerHpCurrent = props.playerHpCurrent,
					playerHpMax = props.playerHpMax,
					hideBattleResources = false,
				}),
				SummonStack1 = summonHpStripStacked({
					slotIndex = 1,
					layoutOrder = 2,
					row = summonSlot1,
					activeSummonEntityId = activeSummonId,
					dimInactiveSummonHpBars = dimInactiveSummonHpBars,
				}),
				SummonStack2 = summonHpStripStacked({
					slotIndex = 2,
					layoutOrder = 3,
					row = summonSlot2,
					activeSummonEntityId = activeSummonId,
					dimInactiveSummonHpBars = dimInactiveSummonHpBars,
				}),
				SummonStack3 = summonHpStripStacked({
					slotIndex = 3,
					layoutOrder = 4,
					row = summonSlot3,
					activeSummonEntityId = activeSummonId,
					dimInactiveSummonHpBars = dimInactiveSummonHpBars,
				}),
			}),
		}),

		HudZone_BottomLeft_PlayerDeck = React.createElement("Frame", {
			Name = "HudZone_BottomLeft_PlayerDeck",
			Visible = not worldPartyHud,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, Constants.HUD_SIDE_INSET, 1, -6),
			Size = UDim2.fromOffset(112, 200),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, {
			Deck = deckBookWithLimit({
				handCount = props.handCount,
				handMax = props.handMax,
			}),
			DarkTome = React.createElement("Frame", {
				Name = "DeckTomeAccent",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.55, 0, 1, 8),
				Size = UDim2.fromOffset(40, 32),
				BackgroundColor3 = Color3.fromRGB(24, 22, 28),
				BorderSizePixel = 0,
				Rotation = 8,
				ZIndex = 0,
			}, {
				Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 3) }),
			}),
		}),

		HudZone_BottomRight_MonsterDeck = React.createElement("Frame", {
			Name = "HudZone_BottomRight_MonsterDeck",
			Visible = not worldPartyHud,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -Constants.HUD_SIDE_INSET, 1, -6),
			Size = UDim2.fromOffset(112, 200),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, {
			MonsterDeckPlaceholder = React.createElement("Frame", {
				Name = "MonsterDeckPlaceholder",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -4),
				Size = UDim2.fromOffset(Constants.DECK_BOOK_WIDTH, Constants.DECK_BOOK_HEIGHT),
				Rotation = -8,
				BackgroundColor3 = Color3.fromRGB(24, 20, 32),
				BackgroundTransparency = 0.08,
				BorderSizePixel = 0,
			}, {
				Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 5) }),
				Stroke = React.createElement("UIStroke", {
					Color = Color3.fromRGB(46, 40, 58),
					Thickness = 2,
					Transparency = 0.35,
				}),
				Accent = React.createElement("Frame", {
					Name = "MonsterDeckPlaceholderAccent",
					AnchorPoint = Vector2.new(0.5, 0.52),
					Position = UDim2.fromScale(0.52, 0.48),
					Size = UDim2.fromOffset(18, 18),
					BackgroundColor3 = Color3.fromRGB(90, 64, 120),
					BorderSizePixel = 0,
				}, {
					R = React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				}),
			}),
			MonsterDeckTomeAccent = React.createElement("Frame", {
				Name = "MonsterDeckTomeAccent",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.45, 0, 1, 8),
				Size = UDim2.fromOffset(36, 28),
				BackgroundColor3 = Color3.fromRGB(16, 18, 28),
				BorderSizePixel = 0,
				Rotation = -6,
				ZIndex = 0,
			}, {
				Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 3) }),
			}),
		}),
		HudZone_BottomMiddle_PartyHealth = React.createElement("Frame", {
			Name = "HudZone_BottomMiddle_PartyHealth",
			Visible = not worldPartyHud,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -244),
			Size = UDim2.fromOffset(320, 220),
			BackgroundTransparency = 1,
			ZIndex = 8,
		}, bottomPartyChildren),
	})
end

return HandChrome
