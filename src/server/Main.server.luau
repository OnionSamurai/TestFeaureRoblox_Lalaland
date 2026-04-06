--[[
	Server bootstrap orchestrator.
	Requires and starts each system module. Add new systems here.
]]

-- Create remotes first (Remotes/init.luau maps to module name "Remotes" in Rojo).
require(script.Parent:WaitForChild("Remotes"))

-- Main.server.luau is a sibling of bootstrap under the Server namespace container
local bootstrap = script.Parent:WaitForChild("bootstrap")

local ProfileServiceBootstrap = require(bootstrap:WaitForChild("Core"):WaitForChild("ProfileService"))
local BattleNetwork = require(script.Parent:WaitForChild("Battle"):WaitForChild("BattleNetwork"))

local function spawnAll(modules: { any })
	for _, module in ipairs(modules) do
		task.spawn(module.start)
	end
end

-- Core: data/profile services that other systems depend on.
local function startCore()
	ProfileServiceBootstrap.start()
end

-- Gameplay/UI phases are placeholders for future growth.
local function startGameplay()
	BattleNetwork.start()
	spawnAll({})
end

local function startUI()
	spawnAll({})
end

startCore()
startGameplay()
startUI()
