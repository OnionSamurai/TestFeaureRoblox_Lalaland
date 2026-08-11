--[[
	Dev mocktest menu — G key. Card grid in scroll region via AdminPanelKit.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Kit = require(
	script.Parent.Parent.Parent:WaitForChild("Client"):WaitForChild("ui"):WaitForChild("AdminShell"):WaitForChild("AdminPanelKit")
)
local Store = require(script.Parent:WaitForChild("DevAdminMenuStore"))
local Actions = require(script.Parent:WaitForChild("DevAdminMenuActions"))

local T = Kit.Tokens

type TabId = "all" | "ui" | "vfx" | "battle"

local function useStore()
	local snapshot, setSnapshot = React.useState(Store.get())
	React.useEffect(function()
		return Store.subscribe(function()
			setSnapshot(Store.get())
		end)
	end, {})
	return snapshot
end

local function runRow(key: string, side: string)
	if side == "client" then
		return Actions.run(key)
	end
	if side == "server" then
		return Actions.runServer(key)
	end
	return { ok = false, code = "INFO_ONLY" }
end

local function entryCategory(side: string, category: string?): string
	if side == "server" then
		return "battle"
	end
	if type(category) == "string" and category ~= "" then
		return category
	end
	return "battle"
end

local function DevAdminMenuApp()
	local snap = useStore()
	local tab, setTab = React.useState("all" :: TabId)

	local function closePanel()
		Store.set({ open = false, statusMessage = nil, statusOk = nil })
	end

	if not snap.open then
		return nil
	end

	local cards: { [string]: any } = {
		Stack = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP),
		}),
		Pad = React.createElement("UIPadding", {
			PaddingTop = UDim.new(0, T.GAP_SM),
			PaddingBottom = UDim.new(0, T.GAP_SM),
			PaddingLeft = UDim.new(0, T.GAP_SM),
			PaddingRight = UDim.new(0, T.GAP_SM),
		}),
	}

	local order = 0
	local function addEntry(key: string, label: string, description: string, side: string, category: string?)
		local cat = entryCategory(side, category)
		if tab ~= "all" and tab ~= cat then
			return
		end
		order += 1
		local sideLabel = side
		if side == "client" then
			sideLabel = "Client"
		elseif side == "server" then
			sideLabel = "Server"
		elseif side == "info" then
			sideLabel = "Info"
		end

		cards["C" .. order] = React.createElement("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, -T.GAP_SM * 2, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, {
			Card = React.createElement(Kit.card, {
			title = label,
			description = description .. "\n[" .. sideLabel .. "]",
			actionLabel = if side == "info" then nil else "Run",
			onAction = if side == "info"
				then nil
				else function()
					local result = runRow(key, side)
					if result.ok then
						Store.set({ statusMessage = ("Ran %s"):format(label), statusOk = true })
					else
						Store.set({
							statusMessage = ("%s: %s"):format(label, tostring(result.code)),
							statusOk = false,
						})
					end
				end,
			}),
		})
	end

	for _, row in snap.serverEntries do
		addEntry(row.key, row.label, row.description, "server", "battle")
	end
	for _, row in snap.clientEntries do
		addEntry(row.key, row.label, row.description, row.side, row.category)
	end

	if order == 0 then
		cards.Empty = React.createElement("Frame", {
			Size = UDim2.new(1, 0, 0, 48),
			BackgroundTransparency = 1,
		}, {
			Label = React.createElement("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = T.FONT_BODY,
				TextSize = 13,
				TextColor3 = T.COL_MUTED,
				Text = "No mocktests in this tab.",
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		})
	end

	local body = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP),
		}),
		Tabs = React.createElement("Frame", {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, T.TAB_H),
			BackgroundTransparency = 1,
		}, {
			Layout = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, T.GAP_SM),
			}),
			All = React.createElement(Kit.tab, {
				label = "All",
				active = tab == "all",
				onClick = function()
					setTab("all")
				end,
			}),
			Ui = React.createElement(Kit.tab, {
				label = "UI",
				active = tab == "ui",
				onClick = function()
					setTab("ui")
				end,
			}),
			Vfx = React.createElement(Kit.tab, {
				label = "VFX",
				active = tab == "vfx",
				onClick = function()
					setTab("vfx")
				end,
			}),
			Battle = React.createElement(Kit.tab, {
				label = "Battle",
				active = tab == "battle",
				onClick = function()
					setTab("battle")
				end,
			}),
		}),
		Scroll = React.createElement("ScrollingFrame", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 1, -(T.TAB_H + T.GAP)),
			BackgroundColor3 = T.COL_SURFACE,
			BorderSizePixel = 0,
			ScrollBarThickness = 5,
			ScrollBarImageColor3 = T.COL_BORDER,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, cards),
	}

	local footer = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP_SM),
		}),
		Status = Kit.statusBar({
			layoutOrder = 1,
			text = snap.statusMessage or "Select a harness card and press Run.",
			ok = snap.statusOk,
		}),
		Close = Kit.ghostButton({
			layoutOrder = 2,
			text = "Close (G)",
			onClick = closePanel,
		}),
	}

	return Kit.shell({
		name = "DevAdminMenuRoot",
		title = "Mocktest Menu",
		hint = "Hotkey: G  ·  Dev harnesses only",
		anchor = Vector2.new(0, 0),
		position = UDim2.new(0, 20, 0, 20),
		onClose = closePanel,
		headerExtra = nil,
		body = body,
		footer = footer,
	})
end

return DevAdminMenuApp
