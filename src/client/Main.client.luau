--[[
	Client bootstrap orchestrator.
	Requires and starts each system module. Add new systems here.
]]

-- bootstrap is a sibling folder under the Client namespace container
local bootstrap = script.Parent:WaitForChild("bootstrap")

local InventoryUIBootstrap = require(bootstrap:WaitForChild("InventoryUI"))
local SummonRosterUIBootstrap = require(bootstrap:WaitForChild("SummonRosterUI"))
local IceSlideBootstrap = require(
	bootstrap:WaitForChild("World"):WaitForChild("Environmment"):WaitForChild("IceSlide")
)
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))
local CardHandPreviewBootstrap = require(bootstrap:WaitForChild("CardHandPreview"))
local SummonVisualSmoother = require(bootstrap:WaitForChild("SummonVisualSmoother"))
local SummonSwitchInput = require(bootstrap:WaitForChild("SummonSwitchInput"))
local BattleSkillVfxClient = require(
	script.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("BattleSkillVfxClient")
)
local BattleDamageVizClient = require(
	script.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("BattleDamageVizClient")
)
local BattleCharacterFaceMonster = require(
	script.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("BattleCharacterFaceMonster")
)
-- Card hand + hand-bar HUD are battle-only; see Devlog/Feature/CoreLog/Card-Summon-Battle-Core.md §0.
-- Mount with: require(bootstrap:WaitForChild("CardHand")).start() when battle session begins (teardown via ScreenGui destroy / janitor).
-- Isolated hand UI dev: toggle in `bootstrap/CardHandPreview.luau` (`ENABLE_CARD_HAND_PREVIEW_AUTOSTART`).

local function spawnAll(modules: { any })
	for _, module in ipairs(modules) do
		task.spawn(module.start)
	end
end

-- Core: client bootstrap currently has no blocking dependency providers.
local function startCore() end

local function startGameplay()
	spawnAll({
		IceSlideBootstrap,
	})
	SummonVisualSmoother.start()
	SummonSwitchInput.start()
	BattleSkillVfxClient.start()
	BattleDamageVizClient.start()
	BattleCharacterFaceMonster.start()
end

local function startUI()
	spawnAll({
		InventoryUIBootstrap,
		SummonRosterUIBootstrap,
	})
	CardHandPreviewBootstrap.autostartIfEnabled()
end

startCore()
startGameplay()
startUI()
