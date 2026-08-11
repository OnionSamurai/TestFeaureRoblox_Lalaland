--!strict
--[[
	Live Admin remotes — operator panel payload.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LiveAdminPolicy = require(script.Parent:WaitForChild("LiveAdminPolicy"))
local LiveAdminAudit = require(script.Parent:WaitForChild("LiveAdminAudit"))

local LiveAdminNetwork = {}

function LiveAdminNetwork.buildPanelPayload(player: Player): { [string]: any }
	return {
		ok = true,
		playerName = player.Name,
		userId = player.UserId,
		placeId = game.PlaceId,
		studio = RunService:IsStudio(),
		playerCount = #Players:GetPlayers(),
		hints = {
			"Extend LiveAdminApp with your game's operator actions.",
			"Dev mocktests use G → Dev Admin Menu (mocktest tree).",
		},
	}
end

local started = false

function LiveAdminNetwork.start()
	if started then
		return
	end
	started = true

	local req = ReplicatedStorage:WaitForChild("Admin_RequestPanel") :: RemoteFunction
	req.OnServerInvoke = function(player: Player)
		if not LiveAdminPolicy.canOpenPanel(player) then
			return { ok = false, code = "not_allowed" }
		end
		LiveAdminAudit.log(player, "open_panel", nil)
		return LiveAdminNetwork.buildPanelPayload(player)
	end
end

return LiveAdminNetwork
