--!strict
--[[
	Isolated in-memory battle view for **CardHand UI preview mocktest only** (`client_mocktest/`).
	Does not receive `BattleStateUpdated`; does not touch server remotes.

	Types alias `HandSessionStore` — do not duplicate `BattleView` (see @mocktest-feature-mirror
	mirror-store parity). Loaded after `PlayerScripts.Client` (CardHandUiPreviewBoot defers require).
]]

local Players = game:GetService("Players")

local HandSessionStore = require(
	Players.LocalPlayer:WaitForChild("PlayerScripts")
		:WaitForChild("Client")
		:WaitForChild("ui")
		:WaitForChild("CardHand")
		:WaitForChild("HandSessionStore")
)

export type CardEntry = HandSessionStore.CardEntry
export type WheelEntry = HandSessionStore.WheelEntry
export type MonsterPreviewView = HandSessionStore.MonsterPreviewView
export type RewardPreviewView = HandSessionStore.RewardPreviewView
export type SpellCooldownView = HandSessionStore.SpellCooldownView
export type SummonPreviewView = HandSessionStore.SummonPreviewView
export type BattleView = HandSessionStore.BattleView

type Listener = () -> ()

local cards: { CardEntry } = {}
local battleSessionId: string? = nil
local ownerKind: "player" | "party"? = nil
local ownerId: string? = nil
local handMax = 4
local seq = 0
local drawWaveEpoch = 0
local energyCurrent = 3
local energyMax = 10
local nextEnergyServerTime = 0
local regenPeriod = 2
local wheels: { WheelEntry } = {}
local enemies: { MonsterPreviewView } = {}
local enemyByTargetId: { [string]: MonsterPreviewView } = {}
local monsterPreview: MonsterPreviewView? = nil
local rewardPreview: RewardPreviewView? = nil
local spellCooldowns: { SpellCooldownView }? = nil
local playerHpCurrent = 100
local playerHpMax = 100
local allyUserIds: { number } = {}
local allyUserIdSet: { [number]: boolean } = {}
local summons: { SummonPreviewView } = {}
local summonByEntityId: { [string]: SummonPreviewView } = {}
local summonHealIdSet: { [string]: boolean } = {}
local rosterSummonDefIds: { string } = {}
local activeSummonEntityId: string? = nil
local benchSummonEntityIds: { string } = {}
local switchCooldownRemaining = 0
local switchEnergyCost = 1
local switchCooldownBypassPending = false
local summonSwitchSeq = 0
local cardSoloIntroSerial: { [string]: number } = {}
local openingDeckIntroPending = true

local listeners: { Listener } = {}

local function notify()
	for _, fn in listeners do
		fn()
	end
end

local function subscribe(fn: Listener): () -> ()
	table.insert(listeners, fn)
	return function()
		for i, v in listeners do
			if v == fn then
				table.remove(listeners, i)
				break
			end
		end
	end
end

local function getBattleView(): BattleView
	return {
		battleSessionId = battleSessionId,
		ownerKind = ownerKind,
		ownerId = ownerId,
		cards = cards,
		handMax = handMax,
		seq = seq,
		drawWaveEpoch = drawWaveEpoch,
		cardSoloIntroSerial = cardSoloIntroSerial,
		energyCurrent = energyCurrent,
		energyMax = energyMax,
		nextEnergyServerTime = nextEnergyServerTime,
		regenPeriod = regenPeriod,
		wheels = wheels,
		enemies = enemies,
		enemyByTargetId = enemyByTargetId,
		monsterPreview = monsterPreview,
		rewardPreview = rewardPreview,
		spellCooldowns = spellCooldowns,
		playerHpCurrent = playerHpCurrent,
		playerHpMax = playerHpMax,
		allyUserIds = allyUserIds,
		allyUserIdSet = allyUserIdSet,
		summons = summons,
		summonByEntityId = summonByEntityId,
		summonHealIdSet = summonHealIdSet,
		rosterSummonDefIds = rosterSummonDefIds,
		activeSummonEntityId = activeSummonEntityId,
		benchSummonEntityIds = benchSummonEntityIds,
		switchCooldownRemaining = switchCooldownRemaining,
		switchEnergyCost = switchEnergyCost,
		switchCooldownBypassPending = switchCooldownBypassPending,
		summonSwitchSeq = summonSwitchSeq,
	}
end

local function bumpSoloIntroFor(instanceId: string)
	local n = (cardSoloIntroSerial[instanceId] or 0) + 1
	cardSoloIntroSerial[instanceId] = n
	local nextMap: { [string]: number } = {}
	for k, v in cardSoloIntroSerial do
		nextMap[k] = v
	end
	cardSoloIntroSerial = nextMap
	notify()
end

local function resetBattle()
	cards = {}
	battleSessionId = nil
	ownerKind = nil
	ownerId = nil
	handMax = 4
	seq = 0
	drawWaveEpoch = 0
	energyCurrent = 3
	energyMax = 10
	nextEnergyServerTime = 0
	regenPeriod = 2
	wheels = {}
	enemies = {}
	enemyByTargetId = {}
	monsterPreview = nil
	rewardPreview = nil
	spellCooldowns = nil
	allyUserIds = {}
	allyUserIdSet = {}
	summons = {}
	summonByEntityId = {}
	summonHealIdSet = {}
	rosterSummonDefIds = {}
	activeSummonEntityId = nil
	benchSummonEntityIds = {}
	switchCooldownRemaining = 0
	switchEnergyCost = 1
	switchCooldownBypassPending = false
	summonSwitchSeq = 0
	cardSoloIntroSerial = {}
	openingDeckIntroPending = true
	notify()
end

local function cloneCards(src: { CardEntry }): { CardEntry }
	local out = table.create(#src)
	for i, e in src do
		out[i] = {
			id = e.id,
			defId = e.defId,
			label = e.label,
			cost = e.cost,
			targetMode = e.targetMode,
			sourceGeneratorId = e.sourceGeneratorId,
		}
	end
	return out
end

local function cloneWheels(src: { WheelEntry }): { WheelEntry }
	local out = table.create(#src)
	for i, e in src do
		out[i] = {
			generatorId = e.generatorId,
			label = e.label,
			progress01 = e.progress01,
			ready = e.ready,
		}
	end
	return out
end

local function cloneEnemies(src: { MonsterPreviewView }): ({ MonsterPreviewView }, { [string]: MonsterPreviewView })
	local nextEnemies = table.create(#src)
	local nextById: { [string]: MonsterPreviewView } = {}
	for i, e in src do
		local row: MonsterPreviewView = {
			battleTargetId = e.battleTargetId,
			displayName = e.displayName,
			monsterId = e.monsterId,
			hpCurrent = e.hpCurrent,
			hpMax = e.hpMax,
			shieldCurrent = e.shieldCurrent,
			shieldMax = e.shieldMax,
			actionCooldownSec = e.actionCooldownSec,
			nextActionServerTime = e.nextActionServerTime,
		}
		nextEnemies[i] = row
		nextById[row.battleTargetId] = row
	end
	return nextEnemies, nextById
end

local function cloneSummons(
	src: { SummonPreviewView },
	allySet: { [number]: boolean }
): ({ SummonPreviewView }, { [string]: SummonPreviewView }, { [string]: boolean })
	local nextSummons = table.create(#src)
	local nextById: { [string]: SummonPreviewView } = {}
	local healSet: { [string]: boolean } = {}
	local myUid = Players.LocalPlayer.UserId
	for i, s in src do
		local row: SummonPreviewView = {
			summonEntityId = s.summonEntityId,
			ownerUserId = s.ownerUserId,
			summonDefId = s.summonDefId,
			label = s.label,
			hpCurrent = s.hpCurrent,
			hpMax = s.hpMax,
			innateAbilityId = s.innateAbilityId,
		}
		nextSummons[i] = row
		nextById[row.summonEntityId] = row
		if row.ownerUserId == myUid or allySet[row.ownerUserId] == true then
			healSet[row.summonEntityId] = true
		end
	end
	return nextSummons, nextById, healSet
end

local function applyFullBattleView(view: BattleView)
	battleSessionId = view.battleSessionId
	ownerKind = view.ownerKind
	ownerId = view.ownerId
	cards = cloneCards(view.cards)
	handMax = math.max(1, view.handMax)
	seq = view.seq
	drawWaveEpoch = math.max(0, view.drawWaveEpoch)
	wheels = cloneWheels(view.wheels)
	local ne, nb = cloneEnemies(view.enemies)
	enemies = ne
	enemyByTargetId = nb
	monsterPreview = view.monsterPreview
	if view.rewardPreview then
		rewardPreview = {
			goldGainMul = view.rewardPreview.goldGainMul,
			expGainMul = view.rewardPreview.expGainMul,
		}
	else
		rewardPreview = nil
	end
	if view.spellCooldowns and #view.spellCooldowns > 0 then
		local sc = table.create(#view.spellCooldowns)
		for i, row in view.spellCooldowns do
			sc[i] = {
				spellId = row.spellId,
				cooldownEndsAtServerTime = row.cooldownEndsAtServerTime,
			}
		end
		spellCooldowns = sc
	else
		spellCooldowns = nil
	end
	playerHpCurrent = view.playerHpCurrent
	playerHpMax = math.max(1, view.playerHpMax)
	energyCurrent = view.energyCurrent
	energyMax = view.energyMax
	nextEnergyServerTime = view.nextEnergyServerTime
	regenPeriod = view.regenPeriod
	if energyCurrent >= energyMax then
		nextEnergyServerTime = 0
	end
	local nextAlly: { number } = {}
	local nextSet: { [number]: boolean } = {}
	for _, uid in view.allyUserIds do
		table.insert(nextAlly, uid)
		nextSet[uid] = true
	end
	allyUserIds = nextAlly
	allyUserIdSet = nextSet

	local ns, nb2, healSet = cloneSummons(view.summons, nextSet)
	summons = ns
	summonByEntityId = nb2
	summonHealIdSet = healSet
	rosterSummonDefIds = table.clone(view.rosterSummonDefIds)
	activeSummonEntityId = view.activeSummonEntityId
	benchSummonEntityIds = table.clone(view.benchSummonEntityIds)
	switchCooldownRemaining = math.max(0, view.switchCooldownRemaining)
	switchEnergyCost = math.max(0, view.switchEnergyCost)
	switchCooldownBypassPending = view.switchCooldownBypassPending
	summonSwitchSeq = math.max(0, view.summonSwitchSeq)

	local sm: { [string]: number } = {}
	for k, v in view.cardSoloIntroSerial do
		sm[k] = v
	end
	cardSoloIntroSerial = sm
	openingDeckIntroPending = false
	notify()
end

return {
	subscribe = subscribe,
	getBattleView = getBattleView,
	resetBattle = resetBattle,
	applyFullBattleView = applyFullBattleView,
	bumpSoloIntroFor = bumpSoloIntroFor,
	defaultPreviewBattleView = function(): BattleView
		local uid = Players.LocalPlayer.UserId
		local previewCards: { CardEntry } = {
			{
				id = "preview_card_1",
				defId = "preview",
				label = "Heal Pulse",
				cost = 1,
				targetMode = "ally|self",
				sourceGeneratorId = "pool_character",
			},
			{
				id = "preview_card_2",
				defId = "preview",
				label = "Arc Bolt",
				cost = 2,
				targetMode = "enemy",
				sourceGeneratorId = "pool_character",
			},
			{
				id = "preview_card_3",
				defId = "preview",
				label = "Guard Sigil",
				cost = 1,
				targetMode = "self",
				sourceGeneratorId = "pool_character",
			},
			{
				id = "preview_card_4",
				defId = "preview",
				label = "Meteor Drop",
				cost = 3,
				targetMode = "enemy|free",
				sourceGeneratorId = "pool_pet",
			},
		}
		local previewEnemy: MonsterPreviewView = {
			battleTargetId = "preview_enemy_1",
			displayName = "Training Dummy",
			monsterId = "preview_dummy",
			hpCurrent = 85,
			hpMax = 120,
			shieldCurrent = 12,
			shieldMax = 20,
			actionCooldownSec = 2.2,
			nextActionServerTime = 0,
		}
		local byId: { [string]: MonsterPreviewView } = { [previewEnemy.battleTargetId] = previewEnemy }
		local previewSummon: SummonPreviewView = {
			summonEntityId = "preview_summon_1",
			ownerUserId = uid,
			summonDefId = "preview_pet",
			label = "Flame Cub",
			hpCurrent = 45,
			hpMax = 60,
			innateAbilityId = "spell_claw_strike",
		}
		local summonById: { [string]: SummonPreviewView } = { [previewSummon.summonEntityId] = previewSummon }
		return {
			battleSessionId = "ui_preview_session",
			ownerKind = "player",
			ownerId = tostring(uid),
			cards = previewCards,
			handMax = math.max(4, #previewCards),
			seq = 1,
			drawWaveEpoch = 1,
			cardSoloIntroSerial = {},
			energyCurrent = 3,
			energyMax = 5,
			nextEnergyServerTime = 0,
			regenPeriod = 2,
			wheels = {
				{ generatorId = "preview_wheel_1", label = "Combo", progress01 = 0.65, ready = false },
			},
			enemies = { previewEnemy },
			enemyByTargetId = byId,
			monsterPreview = previewEnemy,
			rewardPreview = { goldGainMul = 1.2, expGainMul = 1.1 },
			spellCooldowns = {
				{ spellId = "spell_claw_strike", cooldownEndsAtServerTime = 0 },
				{ spellId = "spell_frost_bite", cooldownEndsAtServerTime = 4.5 },
			},
			playerHpCurrent = 72,
			playerHpMax = 100,
			allyUserIds = { uid },
			allyUserIdSet = { [uid] = true },
			summons = { previewSummon },
			summonByEntityId = summonById,
			summonHealIdSet = { [previewSummon.summonEntityId] = true },
			rosterSummonDefIds = { "preview_pet" },
			activeSummonEntityId = previewSummon.summonEntityId,
			benchSummonEntityIds = {},
			switchCooldownRemaining = 0,
			switchEnergyCost = 1,
			switchCooldownBypassPending = false,
			summonSwitchSeq = 0,
		}
	end,
}
