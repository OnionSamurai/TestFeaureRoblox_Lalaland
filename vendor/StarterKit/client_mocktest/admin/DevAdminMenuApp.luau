--!strict
--[[
	Dev Admin Menu React panel (G) — lists mocktest cards from server registry.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Kit = require(
	Players.LocalPlayer:WaitForChild("PlayerScripts")
		:WaitForChild("Client")
		:WaitForChild("ui")
		:WaitForChild("AdminShell")
		:WaitForChild("AdminPanelKit")
)

local Actions = require(script.Parent:WaitForChild("DevAdminMenuActions"))
local Store = require(script.Parent:WaitForChild("DevAdminMenuStore"))
local UiConfig = require(script.Parent:WaitForChild("DevAdminMenuUiConfig"))

export type MenuEntry = {
	key: string,
	label: string,
	description: string,
	category: string,
	side: string,
	policyKey: string,
	enabled: boolean?,
}

local function DevAdminMenuApp(props: { onClose: () -> () })
	local category, setCategory = React.useState("all")
	local entries, setEntries = React.useState({} :: { MenuEntry })
	local status, setStatus = React.useState("")

	React.useEffect(function()
		local remote = ReplicatedStorage:WaitForChild("DevAdmin_RequestPanel") :: RemoteFunction
		local ok, payload = pcall(function()
			return remote:InvokeServer()
		end)
		if not ok or type(payload) ~= "table" or payload.ok ~= true then
			setStatus("Failed to load dev menu registry.")
			return
		end
		local merged: { MenuEntry } = {}
		for _, row in (payload.serverEntries or {}) :: { any } do
			table.insert(merged, row)
		end
		for _, row in (payload.clientEntries or {}) :: { any } do
			table.insert(merged, row)
		end
		setEntries(merged)
		setStatus("Loaded " .. tostring(#merged) .. " entries.")
	end, {})

	local function runEntry(entry: MenuEntry)
		if entry.side == "info" then
			setStatus(entry.description)
			return
		end
		if entry.enabled == false then
			setStatus("Policy off: Workspace.Mocktest_" .. entry.policyKey .. " = false")
			return
		end
		if entry.side == "server" then
			local result = Actions.runServer(entry.key)
			setStatus(if result.ok then "Ran: " .. entry.label else ("Failed: " .. tostring(result.code)))
			return
		end
		local result = Actions.run(entry.key)
		setStatus(if result.ok then "Ran: " .. entry.label else ("Failed: " .. tostring(result.code)))
	end

	local tabChildren: { [string]: any } = {
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, Kit.Tokens.GAP_SM),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for i, cat in ipairs(UiConfig.categories) do
		tabChildren["Tab_" .. cat] = Kit.tab({
			label = string.upper(cat),
			active = category == cat,
			onClick = function()
				setCategory(cat)
			end,
		})
	end

	local listChildren: { [string]: any } = {}
	local order = 0
	for _, entry in entries do
		if category ~= "all" and entry.category ~= category then
			continue
		end
		order += 1
		local canRun = entry.side ~= "info"
		listChildren["Row_" .. entry.key] = Kit.card({
			title = entry.label .. (if entry.side == "info" then " (info)" else ""),
			description = entry.description,
			actionLabel = if canRun then "Run" else nil,
			onAction = if canRun
				then function()
					runEntry(entry)
				end
				else nil,
		})
	end

	local body = {
		Tabs = React.createElement("Frame", {
			Size = UDim2.new(1, 0, 0, Kit.Tokens.TAB_H + 4),
			BackgroundTransparency = 1,
		}, tabChildren),
		List = Kit.scrollList({
			name = "EntryList",
			layoutOrder = 2,
			children = listChildren,
		}),
	}

	local footer = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Kit.Tokens.GAP_SM),
		}),
		Status = Kit.statusBar({ text = status, layoutOrder = 1 }),
	}

	return Kit.shell({
		name = "DevAdminMenu",
		title = UiConfig.panelTitle,
		hint = UiConfig.panelHint,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		onClose = props.onClose,
		body = body,
		footer = footer,
	})
end

return DevAdminMenuApp
