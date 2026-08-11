--[[
	Client bootstrap orchestrator.
	Requires and starts each system module. Add new systems here.

	UI starts before optional VFX so a missing kit module cannot block HUD/ice.
]]

local bootstrap = script.Parent:WaitForChild("bootstrap")

local REQUIRE_TIMEOUT_SEC = 10

local function waitChild(parent: Instance, name: string, timeout: number?): Instance?
	return parent:WaitForChild(name, timeout or REQUIRE_TIMEOUT_SEC)
end

local function requireChild(parent: Instance, name: string, label: string): any?
	local child = waitChild(parent, name)
	if not child then
		warn("[Client Main] missing module:", label, name)
		return nil
	end
	local ok, result = pcall(require, child)
	if not ok then
		warn("[Client Main] require failed:", label, result)
		return nil
	end
	return result
end

local InventoryUIBootstrap = require(bootstrap:WaitForChild("InventoryUI"))
local SummonRosterUIBootstrap = require(bootstrap:WaitForChild("SummonRosterUI"))
local LiveAdminBoot = require(bootstrap:WaitForChild("LiveAdminBoot"))
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))
local SummonVisualSmoother = require(bootstrap:WaitForChild("SummonVisualSmoother"))
local SummonSwitchInput = require(bootstrap:WaitForChild("SummonSwitchInput"))

local iceFolder = waitChild(bootstrap, "World")
local iceEnv = if iceFolder then waitChild(iceFolder, "Environmment") else nil
local IceSlideBootstrap = if iceEnv then requireChild(iceEnv, "IceSlide", "IceSlide") else nil

local vfxFolder = waitChild(script.Parent, "vfx")
local VfxDispatchClient = if vfxFolder then requireChild(vfxFolder, "VfxDispatchClient", "VfxDispatchClient") else nil

local uiFolder = waitChild(script.Parent, "ui")
local cardHandUi = if uiFolder then waitChild(uiFolder, "CardHand") else nil
local BattleSkillVfxClient = if cardHandUi then requireChild(cardHandUi, "BattleSkillVfxClient", "BattleSkillVfxClient") else nil
local BattleDamageVizClient = if cardHandUi then requireChild(cardHandUi, "BattleDamageVizClient", "BattleDamageVizClient") else nil
local BattleCharacterFaceMonster = if cardHandUi
	then requireChild(cardHandUi, "BattleCharacterFaceMonster", "BattleCharacterFaceMonster")
	else nil

local function spawnAll(modules: { any })
	for _, module in ipairs(modules) do
		if module and typeof(module.start) == "function" then
			task.spawn(module.start)
		end
	end
end

local function startCore() end

local function startUI()
	spawnAll({
		InventoryUIBootstrap,
		SummonRosterUIBootstrap,
		LiveAdminBoot,
	})
	task.defer(function()
		CardHandBootstrap.startWorldHud()
	end)
end

local function startGameplay()
	if VfxDispatchClient then
		VfxDispatchClient.start()
	end
	spawnAll({
		IceSlideBootstrap,
	})
	SummonVisualSmoother.start()
	SummonSwitchInput.start()
	if BattleSkillVfxClient then
		BattleSkillVfxClient.start()
	end
	if BattleDamageVizClient then
		BattleDamageVizClient.start()
	end
	if BattleCharacterFaceMonster then
		BattleCharacterFaceMonster.start()
	end
end

startCore()
startUI()
startGameplay()
