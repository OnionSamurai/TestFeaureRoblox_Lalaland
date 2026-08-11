--[[
	Server bootstrap orchestrator.
	Requires and starts each system module. Add new systems here.
]]

-- Create remotes first (Remotes/init.luau maps to module name "Remotes" in Rojo).
require(script.Parent:WaitForChild("Remotes"))

-- Main.server.luau is a sibling of bootstrap under the Server namespace container
local bootstrap = script.Parent:WaitForChild("bootstrap")

local ProfileServiceBootstrap = require(bootstrap:WaitForChild("Core"):WaitForChild("ProfileService"))
local BattleFountain = require(bootstrap:WaitForChild("Core"):WaitForChild("BattleFountain"))
local BattleFolder = script.Parent:WaitForChild("Battle")
local BattleDataFolder = script.Parent:WaitForChild("Data"):WaitForChild("Battle")
local CatalogIndex = require(BattleDataFolder:WaitForChild("CatalogIndex"))
local ValidateCatalogs = require(BattleDataFolder:WaitForChild("ValidateCatalogs"))
--[[
	Boot order: validate battle content links before any session can run.
	Fails fast in Studio if Monster/Summon/Equipment references are broken.
]]
ValidateCatalogs.run(CatalogIndex)

local BattleNetwork = require(BattleFolder:WaitForChild("BattleNetwork"))
local ZoneEncounterDirector = require(BattleFolder:WaitForChild("ZoneEncounterDirector"))
local BattleradiusProximityBattleStarter = require(BattleFolder:WaitForChild("BattleradiusProximityBattleStarter"))
local ShipSystem = require(bootstrap:WaitForChild("Vehicle"):WaitForChild("ShipSystem"))
local LiveAdminBootstrap = require(bootstrap:WaitForChild("LiveAdmin"):WaitForChild("LiveAdminBootstrap"))
local VfxBundleLoadService = require(bootstrap:WaitForChild("VfxBundleLoadService"))
local VfxBundleLoadNetwork = require(bootstrap:WaitForChild("VfxBundleLoadNetwork"))

local function spawnAll(modules: { any })
	for _, module in ipairs(modules) do
		task.spawn(module.start)
	end
end

-- Core: data/profile services that other systems depend on.
local function startCore()
	ProfileServiceBootstrap.start()
	BattleFountain.start(ProfileServiceBootstrap.Profiles)
end

-- Gameplay/UI phases are placeholders for future growth.
local function startGameplay()
	ZoneEncounterDirector.start()
	BattleNetwork.start()
	BattleradiusProximityBattleStarter.start()
	VfxBundleLoadNetwork.start()
	VfxBundleLoadService.start()
	spawnAll({
		ShipSystem,
	})
end

local function startUI()
	spawnAll({
		LiveAdminBootstrap,
	})
end

startCore()
startGameplay()
startUI()
