--[[
	Battle hand + HUD snapshot for React (HandApp). Server is source of truth via applySnapshot.

	Deck intro: first non-empty snapshot after reset bumps `drawWaveEpoch` (staggered batch draw).
	Percard intro: `bumpSoloIntroFor` after shift delay when a new instance id appears.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Types"))

export type CardEntry = {
	id: string,
	defId: string,
	label: string,
	cost: number,
	targetMode: string?,
	--- Server: `pool_character` vs `pool_pet`; used for player-pool (red) styling.
	sourceGeneratorId: string?,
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

export type SummonPreviewView = {
	summonEntityId: string,
	ownerUserId: number,
	summonDefId: string,
	label: string,
	hpCurrent: number,
	hpMax: number,
	innateAbilityId: string?,
}

export type BattleView = {
	battleSessionId: string?,
	ownerKind: "player" | "party"?,
	ownerId: string?,
	cards: { CardEntry },
	handMax: number,
	seq: number,
	drawWaveEpoch: number,
	--- Per card instance: increments → HandCard plays solo deck intro for that card only.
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
	summons: { SummonPreviewView },
	summonByEntityId: { [string]: SummonPreviewView },
	--- Summon ids the local player may target with ally heals (self + party owners).
	summonHealIdSet: { [string]: boolean },
	rosterSummonDefIds: { string },
	activeSummonEntityId: string?,
	benchSummonEntityIds: { string },
	switchCooldownRemaining: number,
	switchEnergyCost: number,
	switchCooldownBypassPending: boolean,
	summonSwitchSeq: number,
}

type Listener = () -> ()

local cards: { CardEntry } = {}
local battleSessionId: string? = nil
local ownerKind: "player" | "party"? = nil
local ownerId: string? = nil
local handMax = 4
local seq = 0
local drawWaveEpoch = 0
local lastServerDrawWave = 0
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
--- After reset: first server snapshot with cards triggers batch deck draw (like opening deal).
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
	-- New table so React/store subscribers see a change if shallow-compared.
	local nextMap: { [string]: number } = {}
	for k, v in cardSoloIntroSerial do
		nextMap[k] = v
	end
	cardSoloIntroSerial = nextMap
	notify()
end

--- Legacy: opening hand from local config only (non–server-driven tests).
local function playOpeningHand(newCards: { { id: string, label: string } })
	local next: { CardEntry } = table.create(#newCards)
	for i, e in newCards do
		next[i] = {
			id = e.id,
			defId = "local",
			label = e.label,
			cost = 1,
		}
	end
	cards = next
	openingDeckIntroPending = false
	drawWaveEpoch += 1
	notify()
end

local function bumpDrawWave()
	if #cards == 0 then
		return
	end
	drawWaveEpoch += 1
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
	lastServerDrawWave = 0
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
	-- Keep last known player HP until first snapshot of next session arrives.
	-- This avoids a visible flash from default 100/100 on re-enter.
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

local function applySnapshot(payload: Types.BattleStatePayload)
	playerHpCurrent = payload.playerHpCurrent or playerHpCurrent
	playerHpMax = math.max(1, payload.playerHpMax or playerHpMax)
	battleSessionId = payload.battleSessionId
	ownerKind = payload.ownerKind
	ownerId = payload.ownerId
	handMax = payload.handMax
	seq = payload.seq
	energyCurrent = payload.energyCurrent
	energyMax = payload.energyMax
	nextEnergyServerTime = payload.nextEnergyServerTime
	regenPeriod = payload.regenPeriod
	if energyCurrent >= energyMax then
		nextEnergyServerTime = 0
	end

	local nextCards: { CardEntry } = table.create(#payload.cards)
	for i, c in payload.cards do
		nextCards[i] = {
			id = c.instanceId,
			defId = c.defId,
			label = c.label,
			cost = c.cost,
			targetMode = c.targetMode,
			sourceGeneratorId = c.sourceGeneratorId,
		}
	end
	cards = nextCards

	if openingDeckIntroPending and #nextCards > 0 then
		openingDeckIntroPending = false
		drawWaveEpoch += 1
	end

	local dw = payload.drawWave
	if typeof(dw) == "number" and dw > 0 and dw ~= lastServerDrawWave then
		lastServerDrawWave = dw
		drawWaveEpoch += 1
	end

	local w = payload.wheels
	local nextWheels: { WheelEntry } = table.create(#w)
	for i, s in w do
		nextWheels[i] = {
			generatorId = s.generatorId,
			label = s.label,
			progress01 = s.progress01,
			ready = s.ready,
		}
	end
	wheels = nextWheels

	local enemyRows = payload.enemies
	if enemyRows and #enemyRows > 0 then
		local nextEnemies: { MonsterPreviewView } = table.create(#enemyRows)
		local nextById: { [string]: MonsterPreviewView } = {}
		for i, e in enemyRows do
			local row = {
				battleTargetId = e.battleTargetId,
				displayName = e.displayName,
				monsterId = e.monsterId,
				hpCurrent = e.hpCurrent,
				hpMax = e.hpMax,
				shieldCurrent = e.shieldCurrent,
				shieldMax = e.shieldMax,
				actionCooldownSec = if typeof(e.actionCooldownSec) == "number" then e.actionCooldownSec else 2.2,
				nextActionServerTime = if typeof(e.nextActionServerTime) == "number" then e.nextActionServerTime else 0,
			}
			nextEnemies[i] = row
			nextById[row.battleTargetId] = row
		end
		enemies = nextEnemies
		enemyByTargetId = nextById
		monsterPreview = nextEnemies[1]
	else
		enemies = {}
		enemyByTargetId = {}
		local mp = payload.monsterPreview
		if mp then
			monsterPreview = {
				battleTargetId = mp.battleTargetId,
				displayName = mp.displayName,
				monsterId = mp.monsterId,
				hpCurrent = mp.hpCurrent,
				hpMax = mp.hpMax,
				shieldCurrent = mp.shieldCurrent,
				shieldMax = mp.shieldMax,
				actionCooldownSec = if typeof(mp.actionCooldownSec) == "number" then mp.actionCooldownSec else 2.2,
				nextActionServerTime = if typeof(mp.nextActionServerTime) == "number" then mp.nextActionServerTime else 0,
			}
			if monsterPreview then
				enemyByTargetId[monsterPreview.battleTargetId] = monsterPreview
				enemies = { monsterPreview }
			end
		else
			monsterPreview = nil
		end
	end

	local rp = payload.rewardPreview
	if rp then
		rewardPreview = {
			goldGainMul = rp.goldGainMul,
			expGainMul = rp.expGainMul,
		}
	else
		rewardPreview = nil
	end

	local sc = payload.spellCooldowns
	if sc and #sc > 0 then
		local nextSc: { SpellCooldownView } = table.create(#sc)
		for i, row in sc do
			nextSc[i] = {
				spellId = row.spellId,
				cooldownEndsAtServerTime = row.cooldownEndsAtServerTime,
			}
		end
		spellCooldowns = nextSc
	else
		spellCooldowns = nil
	end

	local nextAllyIds: { number } = {}
	local nextAllySet: { [number]: boolean } = {}
	local rawAllyIds = payload.allyUserIds
	if rawAllyIds then
		for _, uid in rawAllyIds do
			if typeof(uid) == "number" then
				local n = math.floor(uid)
				table.insert(nextAllyIds, n)
				nextAllySet[n] = true
			end
		end
	end
	allyUserIds = nextAllyIds
	allyUserIdSet = nextAllySet

	local sumRows = payload.summons
	if sumRows and #sumRows > 0 then
		local nextSummons: { SummonPreviewView } = table.create(#sumRows)
		local nextById: { [string]: SummonPreviewView } = {}
		local healSet: { [string]: boolean } = {}
		local lp = Players.LocalPlayer
		local myUid = lp.UserId
		for i, s in sumRows do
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
			if row.ownerUserId == myUid or nextAllySet[row.ownerUserId] == true then
				healSet[row.summonEntityId] = true
			end
		end
		summons = nextSummons
		summonByEntityId = nextById
		summonHealIdSet = healSet
	else
		summons = {}
		summonByEntityId = {}
		summonHealIdSet = {}
	end

	local roster = payload.summonRoster
	if roster then
		rosterSummonDefIds = if roster.rosterSummonDefIds then table.clone(roster.rosterSummonDefIds) else {}
		activeSummonEntityId = roster.activeSummonEntityId
		benchSummonEntityIds = if roster.benchSummonEntityIds then table.clone(roster.benchSummonEntityIds) else {}
		switchCooldownRemaining = if typeof(roster.switchCooldownRemaining) == "number"
			then math.max(0, roster.switchCooldownRemaining)
			else 0
		switchEnergyCost = if typeof(roster.switchEnergyCost) == "number" then math.max(0, roster.switchEnergyCost) else 1
		switchCooldownBypassPending = roster.switchCooldownBypassPending == true
		summonSwitchSeq = if typeof(roster.switchSeq) == "number" then math.max(0, math.floor(roster.switchSeq)) else 0
	else
		rosterSummonDefIds = {}
		activeSummonEntityId = nil
		benchSummonEntityIds = {}
		switchCooldownRemaining = 0
		switchEnergyCost = 1
		switchCooldownBypassPending = false
		summonSwitchSeq = 0
	end

	notify()
end

return {
	subscribe = subscribe,
	getBattleView = getBattleView,
	--- @deprecated Use getBattleView for battle UI.
	getSnapshot = function(): ({ CardEntry }, number)
		return cards, drawWaveEpoch
	end,
	resetBattle = resetBattle,
	playOpeningHand = playOpeningHand,
	bumpDrawWave = bumpDrawWave,
	bumpSoloIntroFor = bumpSoloIntroFor,
	applySnapshot = applySnapshot,
}
