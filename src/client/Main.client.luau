--[[
	Client bootstrap orchestrator.
	Requires and starts each system module. Add new systems here.
]]

-- bootstrap is a sibling folder under the Client namespace container
local bootstrap = script.Parent:WaitForChild("bootstrap")

local UnitSpawnBootstrap = require(bootstrap:WaitForChild("UnitSpawn"))
local CoinsUIBootstrap = require(bootstrap:WaitForChild("CoinsUI"))
local JumpCoinBootstrap = require(bootstrap:WaitForChild("JumpCoin"))
local IceSlideBootstrap = require(
	bootstrap:WaitForChild("World"):WaitForChild("Environmment"):WaitForChild("IceSlide")
)
local DamageNumbersBootstrap = require(bootstrap:WaitForChild("DamageNumbers"))
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))

local function spawnAll(modules: { any })
	for _, module in ipairs(modules) do
		task.spawn(module.start)
	end
end

-- Core: client bootstrap currently has no blocking dependency providers.
local function startCore() end

local function startGameplay()
	spawnAll({
		UnitSpawnBootstrap,
		JumpCoinBootstrap,
		IceSlideBootstrap,
	})
end

local function startUI()
	spawnAll({
		CoinsUIBootstrap,
		DamageNumbersBootstrap,
		CardHandBootstrap,
	})
end

startCore()
startGameplay()
startUI()
