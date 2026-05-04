--!strict
--[[
	Isolated in-memory battle view for **CardHand UI preview only**.
	Does not receive `BattleStateUpdated`; does not touch server remotes.
	Reuses the same `BattleView` shape as `HandSessionStore` for `HandApp`.
]]

local Players = game:GetService("Players")

export type CardEntry = {
	id: string,
	defId: string,
	label: string,
	cost: number,
	targetMode: string?,
}

export type WheelEntry = {
	generatorId: string,
	label: string,
	progress01: number,
	ready: boolean,
}

export type MonsterPreviewView = {
	battleTargetId: string,
	displayName: string,
	monsterId: string,
	hpCurrent: number,
	hpMax: number,
	shieldCurrent: number,
	shieldMax: number,
	actionCooldownSec: number,
	nextActionServerTime: number,
}

export type RewardPreviewView = {
	goldGainMul: number,
	expGainMul: number,
}

export type SpellCooldownView = {
	spellId: string,
	cooldownEndsAtServerTime: number,
}

export type BattleView = {
	battleSessionId: string?,
	ownerKind: "player" | "party"?,
	ownerId: string?,
	cards: { CardEntry },
	handMax: number,
	seq: number,
	drawWaveEpoch: number,
	cardSoloIntroSerial: { [string]: number },
	energyCurrent: number,
	energyMax: number,
	nextEnergyServerTime: number,
	regenPeriod: number,
	wheels: { WheelEntry },
	enemies: { MonsterPreviewView },
	enemyByTargetId: { [string]: MonsterPreviewView },
	monsterPreview: MonsterPreviewView?,
	rewardPreview: RewardPreviewView?,
	spellCooldowns: { SpellCooldownView }?,
	playerHpCurrent: number,
	playerHpMax: number,
	allyUserIds: { number },
	allyUserIdSet: { [number]: boolean },
}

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

--- Replace all preview store fields from a full `BattleView` (e.g. built in `CardHandPreview`).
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
	--- Default preview snapshot; `drawWaveEpoch = 1` so opening deal anim runs.
	defaultPreviewBattleView = function(): BattleView
		local uid = Players.LocalPlayer.UserId
		local previewCards: { CardEntry } = {
			{ id = "preview_card_1", defId = "preview", label = "Heal Pulse", cost = 1, targetMode = "ally|self" },
			{ id = "preview_card_2", defId = "preview", label = "Arc Bolt", cost = 2, targetMode = "enemy" },
			{ id = "preview_card_3", defId = "preview", label = "Guard Sigil", cost = 1, targetMode = "self" },
			{ id = "preview_card_4", defId = "preview", label = "Meteor Drop", cost = 3, targetMode = "enemy|free" },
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
		}
	end,
}
