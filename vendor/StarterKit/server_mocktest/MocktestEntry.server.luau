--[[
	Server mocktest bootstrap (dev Rojo tree only).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() then
	return
end

local DevAdminMenuNetwork = require(script.Parent:WaitForChild("admin"):WaitForChild("DevAdminMenuNetwork"))
DevAdminMenuNetwork.start()
