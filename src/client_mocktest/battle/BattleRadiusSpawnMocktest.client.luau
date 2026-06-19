--[[
	Temporary mocktest input (dev Rojo tree only):
	Battle radius spawn moved to DevAdmin menu (G). This script is intentionally inert.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.BattleRadiusSpawn) then
	return
end

-- Use `client_mocktest/admin/DevAdminMenuBoot.client.luau` (G) → Battle radius markers.
