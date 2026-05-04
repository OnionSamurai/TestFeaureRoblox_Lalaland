--[[
	Summon roster panel: collection (owned) vs battle belt + active companion; belt equip/unequip.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Store = require(script.Parent:WaitForChild("SummonRosterStore"))

type OwnedEntry = Store.OwnedEntry
type BeltSlot = Store.BeltSlot

local PANEL_W = 480
local PANEL_H = 500
local PAD = 16

local function fireSetBelt(op: string, slotIndex: number, summonDefId: string?)
	local ev = ReplicatedStorage:FindFirstChild("SummonRosterSetBelt")
	if not ev or not ev:IsA("RemoteEvent") then
		return
	end
	local guid = HttpService:GenerateGUID(false)
	if op == "equip" and type(summonDefId) == "string" and summonDefId ~= "" then
		(ev :: RemoteEvent):FireServer(guid, "equip", slotIndex, summonDefId)
	elseif op == "clear" then
		(ev :: RemoteEvent):FireServer(guid, "clear", slotIndex)
	end
end

local function beltSlotIndexFor(beltSlots: { BeltSlot }, summonDefId: string): number?
	for _, b in beltSlots do
		if b.summonDefId == summonDefId then
			return b.slotIndex
		end
	end
	return nil
end

local function OwnedRow(props: {
	entry: OwnedEntry,
	activeSummonId: string,
	beltSlots: { BeltSlot },
	layoutOrder: number,
	onEquipToSlot: (slotIndex: number, summonDefId: string) -> (),
})
	local isActive = props.entry.id == props.activeSummonId
	local beltIdx = beltSlotIndexFor(props.beltSlots, props.entry.id)
	local viz = props.entry.worldVisualAsset
	local vizText = if viz and viz ~= "" then (`RS model: Assets.Summons.Base.{viz}`) else "World visual: default orb (no model binding)"

	local function slotBtn(slot: number, label: string)
		return React.createElement("TextButton", {
			Name = "EquipSlot_" .. slot,
			Size = UDim2.fromOffset(36, 26),
			BackgroundColor3 = Color3.fromRGB(36, 52, 68),
			BorderSizePixel = 0,
			Text = label,
			TextColor3 = Color3.fromRGB(220, 235, 255),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			AutoButtonColor = true,
			LayoutOrder = slot,
			[React.Event.Activated] = function()
				props.onEquipToSlot(slot, props.entry.id)
			end,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 7) }),
		})
	end

	return React.createElement("Frame", {
		Name = "Owned_" .. props.entry.id,
		BackgroundColor3 = Color3.fromRGB(22, 26, 32),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 96),
		LayoutOrder = props.layoutOrder,
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 10) }),
		Stroke = React.createElement("UIStroke", {
			Thickness = 1,
			Color = if isActive then Color3.fromRGB(90, 170, 255) else Color3.fromRGB(55, 70, 85),
			Transparency = 0.35,
		}),
		Title = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.new(1, -140, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = props.entry.label,
			TextColor3 = Color3.fromRGB(235, 245, 255),
			Font = Enum.Font.GothamSemibold,
			TextSize = 15,
		}),
		Id = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -140, 0, 16),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = props.entry.id,
			TextColor3 = Color3.fromRGB(150, 170, 188),
			Font = Enum.Font.Code,
			TextSize = 12,
		}),
		Viz = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 44),
			Size = UDim2.new(1, -140, 0, 14),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = vizText,
			TextColor3 = Color3.fromRGB(120, 140, 158),
			Font = Enum.Font.Gotham,
			TextSize = 11,
			TextTransparency = 0.08,
		}),
		Badges = React.createElement("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 10),
			Size = UDim2.fromOffset(120, 52),
		}, (function()
			local badgeKids: { [string]: any } = {
				Layout = React.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Right,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 4),
				}),
			}
			if isActive then
				badgeKids.Active = React.createElement("TextLabel", {
					BackgroundColor3 = Color3.fromRGB(40, 78, 120),
					BorderSizePixel = 0,
					Size = UDim2.fromOffset(108, 20),
					Text = "ACTIVE",
					TextColor3 = Color3.fromRGB(210, 235, 255),
					Font = Enum.Font.GothamBold,
					TextSize = 11,
				}, {
					C = React.createElement("UICorner", { CornerRadius = UDim.new(0, 6) }),
				})
			end
			if typeof(beltIdx) == "number" then
				badgeKids.Belt = React.createElement("TextLabel", {
					BackgroundColor3 = Color3.fromRGB(38, 58, 48),
					BorderSizePixel = 0,
					Size = UDim2.fromOffset(108, 20),
					Text = (`BELT SLOT {beltIdx}`),
					TextColor3 = Color3.fromRGB(200, 245, 210),
					Font = Enum.Font.GothamBold,
					TextSize = 11,
				}, {
					C = React.createElement("UICorner", { CornerRadius = UDim.new(0, 6) }),
				})
			end
			return badgeKids
		end)()),
		EquipBar = React.createElement("Frame", {
			Name = "EquipBar",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -8),
			Size = UDim2.new(1, -20, 0, 34),
		}, {
			List = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			H = React.createElement("TextLabel", {
				LayoutOrder = 0,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(78, 28),
				Text = "Equip →",
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromRGB(170, 190, 210),
				Font = Enum.Font.GothamSemibold,
				TextSize = 12,
			}),
			S1 = slotBtn(1, "1"),
			S2 = slotBtn(2, "2"),
			S3 = slotBtn(3, "3"),
		}),
	})
end

local function BeltStrip(props: {
	beltSlots: { BeltSlot },
	onClearSlot: (slotIndex: number) -> (),
})
	local byIdx: { [number]: BeltSlot } = {}
	for _, b in props.beltSlots do
		byIdx[b.slotIndex] = b
	end

	local children: { [string]: any } = {
		List = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
	}
	for i = 1, 3 do
		local b = byIdx[i]
		children["S" .. i] = React.createElement("Frame", {
			Name = "BeltSlot_" .. i,
			BackgroundColor3 = Color3.fromRGB(26, 32, 40),
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(136, 62),
			LayoutOrder = i,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Stroke = React.createElement("UIStroke", {
				Thickness = 1,
				Color = Color3.fromRGB(70, 90, 110),
				Transparency = 0.3,
			}),
			Clear = b and React.createElement("TextButton", {
				Name = "Clear",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 4),
				Size = UDim2.fromOffset(22, 22),
				BackgroundColor3 = Color3.fromRGB(48, 36, 36),
				BorderSizePixel = 0,
				Text = "×",
				TextColor3 = Color3.fromRGB(255, 220, 210),
				Font = Enum.Font.GothamBold,
				TextSize = 16,
				AutoButtonColor = true,
				[React.Event.Activated] = function()
					props.onClearSlot(i)
				end,
			}, {
				Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 6) }),
			}) or nil,
			Slot = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(8, 6),
				Size = UDim2.new(1, -16, 0, 16),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = (`Slot {i}`),
				TextColor3 = Color3.fromRGB(150, 175, 195),
				Font = Enum.Font.Gotham,
				TextSize = 12,
			}),
			Name = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(8, 28),
				Size = UDim2.new(1, -16, 0, 30),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = if b then b.label else "— empty —",
				TextColor3 = if b then Color3.fromRGB(230, 240, 255) else Color3.fromRGB(100, 115, 130),
				Font = Enum.Font.GothamSemibold,
				TextSize = 14,
				TextWrapped = true,
			}),
		})
	end

	return React.createElement("Frame", {
		Name = "BeltStrip",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, children)
end

local function SummonRosterApp(props: { onClose: () -> () })
	local snap, setSnap = React.useState(Store.get())

	React.useEffect(function()
		Store.start()
		local unsub = Store.subscribe(function(s)
			setSnap(s)
		end)
		return function()
			unsub()
		end
	end, {})

	local listChildren: { [string]: any } = {
		Pad = React.createElement("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 8),
		}),
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	}
	for i, entry in ipairs(snap.ownedEntries) do
		listChildren["R_" .. entry.id] = React.createElement(OwnedRow, {
			entry = entry,
			activeSummonId = snap.activeSummonId,
			beltSlots = snap.beltSlots,
			layoutOrder = i,
			onEquipToSlot = function(slotIdx: number, summonDefId: string)
				fireSetBelt("equip", slotIdx, summonDefId)
			end,
		})
	end

	local devNote = if snap.devBypassOwnership
		then "Dev: battle card ownership still bypasses the card catalog (devBypassOwnership). Owned list shows unlocked summons, or belt/active when collections are empty."
		else "Owned list: Battle.ownedSummonIds (or inferred from belt/active when empty). Belt: Battle.summonLoadoutIds. × clears a slot (min 1 on belt)."

	return React.createElement("Frame", {
		Name = "SummonRosterRoot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PANEL_W, PANEL_H),
		BackgroundColor3 = Color3.fromRGB(12, 14, 18),
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 14) }),
		Stroke = React.createElement("UIStroke", {
			Thickness = 1,
			Color = Color3.fromRGB(75, 110, 140),
			Transparency = 0.25,
		}),
		Close = React.createElement("TextButton", {
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 10),
			Size = UDim2.fromOffset(34, 34),
			BackgroundColor3 = Color3.fromRGB(36, 42, 52),
			Text = "×",
			TextColor3 = Color3.fromRGB(220, 230, 240),
			Font = Enum.Font.GothamBold,
			TextSize = 22,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			[React.Event.Activated] = props.onClose,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 8) }),
		}),
		Header = React.createElement("Frame", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 78),
			BackgroundTransparency = 1,
		}, {
			Title = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(PAD, 12),
				Size = UDim2.new(1, -60, 0, 26),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "Summons",
				TextColor3 = Color3.fromRGB(235, 245, 255),
				Font = Enum.Font.GothamBlack,
				TextSize = 22,
			}),
			Sub = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(PAD, 40),
				Size = UDim2.new(1, -2 * PAD, 0, 34),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextWrapped = true,
				Text = devNote,
				TextColor3 = Color3.fromRGB(165, 185, 205),
				Font = Enum.Font.Gotham,
				TextSize = 12,
			}),
		}),
		ActiveBar = React.createElement("Frame", {
			Name = "ActiveBar",
			Position = UDim2.fromOffset(PAD, 86),
			Size = UDim2.new(1, -2 * PAD, 0, 36),
			BackgroundColor3 = Color3.fromRGB(24, 40, 58),
			BorderSizePixel = 0,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0, 8) }),
			Label = React.createElement("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -20, 1, 0),
				Position = UDim2.fromOffset(12, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = if snap.activeSummonLabel ~= "" and snap.activeSummonId ~= ""
					then (`Companion now: {snap.activeSummonLabel}  ({snap.activeSummonId})`)
					else "Companion: —",
				TextColor3 = Color3.fromRGB(210, 230, 255),
				Font = Enum.Font.GothamSemibold,
				TextSize = 14,
			}),
		}),
		BeltLabel = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(PAD, 128),
			Size = UDim2.new(1, -2 * PAD, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Battle belt (equipped for switch / F-cycle)",
			TextColor3 = Color3.fromRGB(200, 215, 230),
			Font = Enum.Font.GothamSemibold,
			TextSize = 13,
		}),
		BeltWrap = React.createElement("Frame", {
			Name = "BeltWrap",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(PAD, 152),
			Size = UDim2.new(1, -2 * PAD, 0, 70),
		}, {
			Strip = React.createElement(BeltStrip, {
				beltSlots = snap.beltSlots,
				onClearSlot = function(slotIdx: number)
					fireSetBelt("clear", slotIdx, nil)
				end,
			}),
		}),
		OwnedLabel = React.createElement("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(PAD, 230),
			Size = UDim2.new(1, -2 * PAD, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Owned (collection)",
			TextColor3 = Color3.fromRGB(200, 215, 230),
			Font = Enum.Font.GothamSemibold,
			TextSize = 13,
		}),
		Scroll = React.createElement("ScrollingFrame", {
			Name = "OwnedScroll",
			Position = UDim2.fromOffset(PAD, 256),
			Size = UDim2.new(1, -2 * PAD, 1, -272),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.fromOffset(0, 0),
		}, listChildren),
	})
end

return SummonRosterApp
