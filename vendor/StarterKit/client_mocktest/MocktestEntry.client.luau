--[[
	Client mocktest bootstrap (dev Rojo tree only — omitted from production.project.json).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() then
	return
end

-- Dev Admin Menu (G): `admin/DevAdminMenuBoot.client.luau` self-boots.
-- VFX Command Bar helpers: `server_mocktest/vfx/VfxOrchestratorCommands`.
