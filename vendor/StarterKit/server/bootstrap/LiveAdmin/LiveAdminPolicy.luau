--!strict
--[[
	Who may open the Live Admin panel.
]]

local RunService = game:GetService("RunService")
local LiveAdminConfig = require(script.Parent.Parent.Parent:WaitForChild("config"):WaitForChild("LiveAdminConfig"))

local LiveAdminPolicy = {}

function LiveAdminPolicy.canOpenPanel(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	local groupId = LiveAdminConfig.operatorGroupId
	if groupId <= 0 then
		return false
	end
	local ok, rank = pcall(function()
		return player:GetRankInGroup(groupId)
	end)
	if not ok or typeof(rank) ~= "number" then
		return false
	end
	return rank >= LiveAdminConfig.minOperatorRank
end

return LiveAdminPolicy
