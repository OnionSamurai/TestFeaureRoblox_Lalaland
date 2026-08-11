--!strict
--[[
	Production Live Admin React panel (] key).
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

local UiConfig = require(script.Parent:WaitForChild("LiveAdminUiConfig"))

local function LiveAdminApp(props: { onClose: () -> () })
	local payload, setPayload = React.useState(nil :: { [string]: any }?)
	local status, setStatus = React.useState("")

	React.useEffect(function()
		local remote = ReplicatedStorage:WaitForChild("Admin_RequestPanel") :: RemoteFunction
		local ok, result = pcall(function()
			return remote:InvokeServer()
		end)
		if not ok or type(result) ~= "table" then
			setStatus("Request failed.")
			return
		end
		if result.ok ~= true then
			setStatus("Not authorized: " .. tostring(result.code))
			return
		end
		setPayload(result)
		setStatus("Session loaded.")
	end, {})

	local infoText = if payload
		then ("Place %d · %d players · %s"):format(
			payload.placeId or 0,
			payload.playerCount or 0,
			if payload.studio then "Studio" else "Live"
		)
		else status

	local bodyChildren: { [string]: any } = {
		Info = Kit.statusBar({ text = infoText, ok = payload ~= nil, layoutOrder = 1 }),
	}

	if payload and payload.hints then
		for i, hint in ipairs(payload.hints) do
			bodyChildren["Hint_" .. i] = Kit.card({
				title = "Hint",
				description = hint,
			})
		end
	end

	local body = {
		List = Kit.scrollList({
			name = "LiveAdminBody",
			children = bodyChildren,
		}),
	}

	local footer = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Kit.Tokens.GAP_SM),
		}),
		Status = Kit.statusBar({ text = status, layoutOrder = 1 }),
		CloseBtn = Kit.ghostButton({
			text = "Close",
			layoutOrder = 2,
			onClick = props.onClose,
		}),
	}

	return Kit.shell({
		name = "LiveAdmin",
		title = UiConfig.panelTitle,
		hint = UiConfig.panelHint,
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -16, 0, 16),
		onClose = props.onClose,
		body = body,
		footer = footer,
	})
end

return LiveAdminApp
