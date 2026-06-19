--[[
	Live admin panel — `]` key. Two-column scroll layout via AdminPanelKit.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Kit = require(script.Parent.Parent:WaitForChild("AdminShell"):WaitForChild("AdminPanelKit"))
local Store = require(script.Parent:WaitForChild("LiveAdminStore"))

local T = Kit.Tokens
local APPLY_REMOTE = "Admin_ApplyModifier"

local function useStore()
	local snapshot, setSnapshot = React.useState(Store.get())
	React.useEffect(function()
		return Store.subscribe(function()
			setSnapshot(Store.get())
		end)
	end, {})
	return snapshot
end

local function scopeLabel(scope: string): string
	if scope == "reward" then
		return "Reward"
	end
	if scope == "player" then
		return "Combat"
	end
	if scope == "enemyMonster" then
		return "World"
	end
	return scope
end

local function LiveAdminApp()
	local snap = useStore()
	local selectedUserId, setSelectedUserId = React.useState(nil :: number?)
	local selectedModifierId, setSelectedModifierId = React.useState(nil :: string?)
	local selectedPreset, setSelectedPreset = React.useState("30m")
	local scopeFilter, setScopeFilter = React.useState("all")

	React.useEffect(function()
		if snap.open and #snap.players > 0 and selectedUserId == nil then
			setSelectedUserId(snap.players[1].userId)
		end
	end, { snap.open, snap.players, selectedUserId })

	local filteredModifiers = React.useMemo(function()
		local out = {}
		for _, row in snap.modifiers do
			local include = false
			if scopeFilter == "all" then
				include = true
			elseif scopeFilter == "reward" then
				include = row.scope == "reward"
			elseif scopeFilter == "combat" then
				include = row.scope == "player"
			elseif scopeFilter == "world" then
				include = row.scope == "enemyMonster"
			end
			if include then
				table.insert(out, row)
			end
		end
		return out
	end, { snap.modifiers, scopeFilter })

	local selectedPlayerName = React.useMemo(function()
		for _, row in snap.players do
			if row.userId == selectedUserId then
				return row.name
			end
		end
		return nil
	end, { snap.players, selectedUserId })

	local function applyModifier()
		if not selectedUserId or not selectedModifierId then
			Store.set({ statusMessage = "Select a player and modifier first.", statusOk = false })
			return
		end
		local remote = ReplicatedStorage:FindFirstChild(APPLY_REMOTE)
		if not remote or not remote:IsA("RemoteFunction") then
			Store.set({ statusMessage = "Admin remote missing.", statusOk = false })
			return
		end
		local ok, result = pcall(function()
			return remote:InvokeServer({
				targetUserId = selectedUserId,
				modifierId = selectedModifierId,
				durationPreset = selectedPreset,
			})
		end)
		if not ok or type(result) ~= "table" then
			Store.set({ statusMessage = "Apply failed (network).", statusOk = false })
			return
		end
		if result.ok then
			Store.set({
				statusMessage = ("Applied %s to %s for %s"):format(
					selectedModifierId,
					selectedPlayerName or tostring(selectedUserId),
					selectedPreset
				),
				statusOk = true,
			})
		else
			Store.set({
				statusMessage = ("Rejected: %s"):format(tostring(result.code)),
				statusOk = false,
			})
		end
	end

	local function closePanel()
		Store.set({ open = false, statusMessage = nil, statusOk = nil })
	end

	if not snap.open then
		return nil
	end

	local playerRows: { [string]: any } = {}
	for i, row in snap.players do
		playerRows["P" .. i] = React.createElement(Kit.selectRow, {
			key = "player_" .. i,
			title = row.name,
			subtitle = "UserId " .. tostring(row.userId),
			active = row.userId == selectedUserId,
			onClick = function()
				setSelectedUserId(row.userId)
			end,
		})
	end
	if #snap.players == 0 then
		playerRows.Empty = React.createElement(Kit.statusBar, { text = "No players in server.", ok = nil })
	end

	local modRows: { [string]: any } = {}
	for i, row in filteredModifiers do
		local subtitle = ("%s · %s %s"):format(scopeLabel(row.scope), row.op, tostring(row.value))
		modRows["M" .. i] = React.createElement(Kit.selectRow, {
			key = "mod_" .. i,
			title = row.id,
			subtitle = subtitle,
			active = row.id == selectedModifierId,
			onClick = function()
				setSelectedModifierId(row.id)
			end,
		})
	end
	if #filteredModifiers == 0 then
		modRows.Empty = React.createElement(Kit.statusBar, { text = "No modifiers in this filter.", ok = nil })
	end

	local scopeTabs = React.createElement("Frame", {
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
			active = scopeFilter == "all",
			onClick = function()
				setScopeFilter("all")
				setSelectedModifierId(nil)
			end,
		}),
		Reward = React.createElement(Kit.tab, {
			label = "Reward",
			active = scopeFilter == "reward",
			onClick = function()
				setScopeFilter("reward")
				setSelectedModifierId(nil)
			end,
		}),
		Combat = React.createElement(Kit.tab, {
			label = "Combat",
			active = scopeFilter == "combat",
			onClick = function()
				setScopeFilter("combat")
				setSelectedModifierId(nil)
			end,
		}),
		World = React.createElement(Kit.tab, {
			label = "World",
			active = scopeFilter == "world",
			onClick = function()
				setScopeFilter("world")
				setSelectedModifierId(nil)
			end,
		}),
	})

	local body = {
		BodyLayout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP),
		}),
		ScopeTabs = scopeTabs,
		Columns = React.createElement("Frame", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 1, -(T.TAB_H + T.GAP)),
			BackgroundTransparency = 1,
		}, {
			Row = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, T.GAP),
			}),
			PlayersCol = React.createElement("Frame", {
				Name = "PlayersCol",
				Size = UDim2.new(0.44, -T.GAP / 2, 1, 0),
				BackgroundTransparency = 1,
			}, {
				ColLayout = React.createElement("UIListLayout", {
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, T.GAP_SM),
				}),
				Label = Kit.sectionLabel({ text = "Target player", layoutOrder = 1 }),
				ListHost = React.createElement("Frame", {
					LayoutOrder = 2,
					Size = UDim2.new(1, 0, 1, -(T.SECTION_LABEL_H + T.GAP_SM)),
					BackgroundTransparency = 1,
				}, {
					List = Kit.scrollList({ name = "PlayerList", children = playerRows }),
				}),
			}),
			ModsCol = React.createElement("Frame", {
				Name = "ModsCol",
				Size = UDim2.new(0.56, -T.GAP / 2, 1, 0),
				BackgroundTransparency = 1,
			}, {
				ColLayout = React.createElement("UIListLayout", {
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, T.GAP_SM),
				}),
				Label = Kit.sectionLabel({ text = "Modifier", layoutOrder = 1 }),
				ListHost = React.createElement("Frame", {
					LayoutOrder = 2,
					Size = UDim2.new(1, 0, 1, -(T.SECTION_LABEL_H + T.GAP_SM)),
					BackgroundTransparency = 1,
				}, {
					List = Kit.scrollList({ name = "ModList", children = modRows }),
				}),
			}),
		}),
	}

	local chipRow: { [string]: any } = {
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, T.GAP_SM),
		}),
	}
	for _, preset in snap.durationPresets do
		chipRow[preset] = React.createElement(Kit.chip, {
			label = preset,
			active = selectedPreset == preset,
			width = 52,
			onClick = function()
				setSelectedPreset(preset)
			end,
		})
	end

	local footer = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP_SM),
		}),
		DurLabel = Kit.sectionLabel({ text = "Duration", layoutOrder = 1 }),
		Chips = React.createElement("Frame", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, T.CHIP_H),
			BackgroundTransparency = 1,
		}, chipRow),
		Summary = Kit.statusBar({
			layoutOrder = 3,
			text = if selectedUserId and selectedModifierId
				then ("Ready: %s → %s (%s)"):format(
					selectedPlayerName or tostring(selectedUserId),
					selectedModifierId,
					selectedPreset
				)
				else "Pick player + modifier, then Apply.",
			ok = nil,
		}),
		Apply = Kit.primaryButton({
			layoutOrder = 4,
			text = "Apply modifier",
			onClick = applyModifier,
		}),
		Status = Kit.statusBar({
			layoutOrder = 5,
			text = snap.statusMessage or "",
			ok = snap.statusOk,
		}),
	}

	return Kit.shell({
		name = "LiveAdminRoot",
		title = "Live Admin",
		hint = "Hotkey: ]  ·  Server-authoritative apply",
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -20, 0, 20),
		onClose = closePanel,
		headerExtra = nil,
		body = body,
		footer = footer,
	})
end

return LiveAdminApp
