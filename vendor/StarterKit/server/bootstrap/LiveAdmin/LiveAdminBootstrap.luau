--[[
	Live Admin server bootstrap.
]]

local LiveAdminNetwork = require(script.Parent:WaitForChild("LiveAdminNetwork"))

local LiveAdminBootstrap = {}

function LiveAdminBootstrap.start()
	LiveAdminNetwork.start()
end

return LiveAdminBootstrap
