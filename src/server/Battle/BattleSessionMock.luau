--[[
	Per-player mock battle: energy regen, **full hand at start**, **two generators**
	(character + pet). Ongoing cards enter when a generator finishes a cycle (`armed`);
	delivery order is `deliveryTurnOrder` (round-robin: deliverer moves to back after each card).
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Types"))
local EffectiveStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("EffectiveStats"))
local CatalogIndex = require(script.Parent:WaitForChild("Data"):WaitForChild("CatalogIndex"))
local ModifierDefs = CatalogIndex.ModifierDefs
local ModifierRuntime = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Modifiers"):WaitForChild("Runtime"))
local ModifierEvaluator = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Modifiers"):WaitForChild("Evaluator"))

local HandService = require(script.Parent:WaitForChild("HandService"))
local CardManager = require(script.Parent:WaitForChild("CardManager"))
local MockGenerators = require(script.Parent:WaitForChild("MockGenerators"))
local EquipmentDefs = CatalogIndex.EquipmentDefs

export type GeneratorRuntime = {
	generatorId: string,
	label: string,
	cycleDuration: number,
	poolDefIds: { string },
	--- 0..1 while cycling; when a cycle completes, `armed` is set and progress stays at 1 until delivery.
	progress01: number,
	--- Cycle finished: a card is owed to the hand until delivered.
	armed: boolean,
}

export type BattleSessionMock = {
	player: Player,
	seq: number,
	drawWave: number,
	hand: HandService.HandService,
	catalog: any,
	currentEnergy: number,
	maxEnergy: number,
	regenPeriod: number,
	nextEnergyServerTime: number,
	rewardModifierInstances: { ModifierRuntime.ModifierInstance },
	generators: { GeneratorRuntime },
	--- 1-based generator indices: first **armed** in this order delivers, then moves to **back**.
	deliveryTurnOrder: { number },
	destroyed: boolean,
}

local BattleSessionMock = {}
BattleSessionMock.__index = BattleSessionMock

local function cloneCards(cards: { Types.CardInstance }): { Types.CardInstance }
	local out = table.create(#cards)
	for i, c in cards do
		out[i] = {
			instanceId = c.instanceId,
			defId = c.defId,
			label = c.label,
			cost = c.cost,
		}
	end
	return out
end

local function buildUnionPool(generators: { GeneratorRuntime }): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, g in generators do
		for _, id in g.poolDefIds do
			if not seen[id] then
				seen[id] = true
				table.insert(out, id)
			end
		end
	end
	return out
end

local function appendModifierInstancesFromEquipment(
	out: { ModifierRuntime.ModifierInstance },
	equippedEquipmentIds: { string },
	now: number
)
	for _, equipmentId in equippedEquipmentIds do
		local equipment = EquipmentDefs.get(equipmentId)
		if equipment then
			for _, modifierId in equipment.grantsModifierIds do
				table.insert(out, {
					instanceId = ("equip_%s_%s"):format(equipmentId, modifierId),
					modifierId = modifierId,
					appliedAtServerTime = now,
					durationSec = 0, -- active while equipped
					source = ("equipment:%s"):format(equipmentId),
				})
			end
		end
	end
end

function BattleSessionMock.new(
	player: Player,
	catalog: any,
	mockSheet: {
		maxEnergy: number,
		startingEnergy: number,
		regenPeriod: number,
		baseHandMax: number,
		extraHandMax: number,
		rewardModifierInstances: { ModifierRuntime.ModifierInstance }?,
		equippedEquipmentIds: { string }?,
	}
): BattleSessionMock
	local now = Workspace:GetServerTimeNow()
	local handMax = EffectiveStats.effectiveHandMax(mockSheet.baseHandMax, mockSheet.extraHandMax)
	local genConfigs = MockGenerators.buildDefaultGenerators(catalog.allDefIds())
	local generators: { GeneratorRuntime } = {}
	for _, sc in genConfigs do
		table.insert(generators, {
			generatorId = sc.generatorId,
			label = sc.label,
			cycleDuration = sc.cycleDuration,
			poolDefIds = sc.poolDefIds,
			progress01 = 0,
			armed = false,
		})
	end

	local deliveryTurnOrder = table.create(#generators)
	for i = 1, #generators do
		deliveryTurnOrder[i] = i
	end

	local rewardModifierInstances: { ModifierRuntime.ModifierInstance } = {}
	for _, instance in (mockSheet.rewardModifierInstances or {}) do
		table.insert(rewardModifierInstances, {
			instanceId = instance.instanceId,
			modifierId = instance.modifierId,
			appliedAtServerTime = if instance.appliedAtServerTime > 0 then instance.appliedAtServerTime else now,
			durationSec = instance.durationSec,
			source = instance.source,
		})
	end
	appendModifierInstancesFromEquipment(rewardModifierInstances, mockSheet.equippedEquipmentIds or {}, now)

	local self = setmetatable({
		player = player,
		seq = 0,
		drawWave = 0,
		hand = HandService.new(handMax),
		catalog = catalog,
		currentEnergy = mockSheet.startingEnergy,
		maxEnergy = mockSheet.maxEnergy,
		regenPeriod = mockSheet.regenPeriod,
		nextEnergyServerTime = 0,
		rewardModifierInstances = rewardModifierInstances,
		generators = generators,
		deliveryTurnOrder = deliveryTurnOrder,
		destroyed = false,
	}, BattleSessionMock)

	self:_fillOpeningHand()
	self.seq += 1
	self:_scheduleEnergyRegenIfNeeded()
	return self :: any
end

function BattleSessionMock:getRewardMultipliers(): { goldGain: number, expGain: number }
	local now = Workspace:GetServerTimeNow()
	local rewardRows = ModifierRuntime.activeRowsByScope(
		self.rewardModifierInstances,
		"reward",
		now,
		ModifierDefs.get
	)
	local evaluated = ModifierEvaluator.evaluate({
		goldGain = 1,
		expGain = 1,
	}, rewardRows)

	return {
		goldGain = evaluated.goldGain,
		expGain = evaluated.expGain,
	}
end

function BattleSessionMock:_fillOpeningHand()
	local pool = buildUnionPool(self.generators)
	if #pool == 0 then
		return
	end
	while self.hand:emptySlots() > 0 do
		local defId = CardManager.pickRandomDefId(pool)
		if not defId then
			break
		end
		local card = CardManager.createInstanceFromDef(self.catalog, defId)
		if not card then
			break
		end
		if not self.hand:tryAddOne(card) then
			break
		end
	end
end

function BattleSessionMock:destroy()
	self.destroyed = true
end

function BattleSessionMock:buildSnapshot(): Types.BattleStatePayload
	local empty = self.hand:emptySlots()
	local wheels: { Types.GeneratorWheelSnapshot } = table.create(#self.generators)
	for _, g in self.generators do
		table.insert(wheels, {
			generatorId = g.generatorId,
			label = g.label,
			progress01 = if g.armed then 1 else g.progress01,
			ready = g.armed and empty <= 0,
		})
	end

	return {
		seq = self.seq,
		handMax = self.hand.handMax,
		cards = cloneCards(self.hand.cards),
		energyCurrent = self.currentEnergy,
		energyMax = self.maxEnergy,
		nextEnergyServerTime = self.nextEnergyServerTime,
		regenPeriod = self.regenPeriod,
		wheels = wheels,
		drawWave = self.drawWave,
	}
end

function BattleSessionMock:_scheduleEnergyRegenIfNeeded()
	if self.currentEnergy >= self.maxEnergy then
		self.nextEnergyServerTime = 0
		return
	end
	local now = Workspace:GetServerTimeNow()
	self.nextEnergyServerTime = now + self.regenPeriod
end

function BattleSessionMock:_energyTick()
	if self.currentEnergy >= self.maxEnergy then
		self.nextEnergyServerTime = 0
		return
	end
	if self.nextEnergyServerTime <= 0 then
		self:_scheduleEnergyRegenIfNeeded()
		return
	end
	local now = Workspace:GetServerTimeNow()
	if now < self.nextEnergyServerTime then
		return
	end
	self.currentEnergy += 1
	self.seq += 1
	if self.currentEnergy >= self.maxEnergy then
		self.nextEnergyServerTime = 0
	else
		self.nextEnergyServerTime = now + self.regenPeriod
	end
end

function BattleSessionMock:_deliverArmedGenerator(g: GeneratorRuntime): boolean
	if not g.armed or self.hand:emptySlots() <= 0 then
		return false
	end
	local defId = CardManager.pickRandomDefId(g.poolDefIds)
	if not defId then
		return false
	end
	local card = CardManager.createInstanceFromDef(self.catalog, defId)
	if not card then
		return false
	end
	if not self.hand:tryAddOne(card) then
		return false
	end
	g.armed = false
	g.progress01 = 0
	self.seq += 1
	return true
end

function BattleSessionMock:_advanceGenerator(g: GeneratorRuntime, dt: number)
	if g.armed then
		return
	end
	local nextProgress = g.progress01 + dt / g.cycleDuration
	if nextProgress < 1 then
		g.progress01 = nextProgress
		return
	end
	g.progress01 = 1
	g.armed = true
	self.seq += 1
end

function BattleSessionMock:_deliverOneFromTurnQueue(): boolean
	if self.hand:emptySlots() <= 0 then
		return false
	end
	for pos, genIndex in ipairs(self.deliveryTurnOrder) do
		local g = self.generators[genIndex]
		if g.armed and self:_deliverArmedGenerator(g) then
			table.remove(self.deliveryTurnOrder, pos)
			table.insert(self.deliveryTurnOrder, genIndex)
			return true
		end
	end
	return false
end

function BattleSessionMock:update(dt: number)
	if self.destroyed then
		return
	end
	self:_energyTick()
	for _, g in self.generators do
		self:_advanceGenerator(g, dt)
	end
	self:_deliverOneFromTurnQueue()
end

export type PlayResult = { ok: boolean, reason: string? }

function BattleSessionMock:tryPlayCard(instanceId: string, targetName: string): PlayResult
	local card = self.hand:findByInstanceId(instanceId)
	if not card then
		return { ok = false, reason = "not_in_hand" }
	end
	if self.currentEnergy < card.cost then
		return { ok = false, reason = "not_enough_energy" }
	end

	print(
		"[BattleSessionMock] destroy anim placeholder | played",
		card.label,
		"(" .. card.defId .. ") on monster",
		targetName
	)

	self.currentEnergy -= card.cost
	self.hand:removeByInstanceId(instanceId)
	self.seq += 1
	self:_scheduleEnergyRegenIfNeeded()

	self:_deliverOneFromTurnQueue()

	return { ok = true }
end

return BattleSessionMock
