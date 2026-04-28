--[[
	Per-player battle session: energy regen, opening hand, two generators (character + summon pools),
	encounter HP with enemyMonster modifiers, spell cooldowns (server time), play validation.

	Battle **start** uses fixed `BATTLE_START_ENERGY` + `BATTLE_START_DRAW_COUNT` (not "fill all hand slots"),
	so larger `handMax` from equipment does not change the opening 3 energy / 4 cards baseline.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Sift = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("sift"))

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Types"))
local PrdCoin = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("PrdCoin"))
local EffectiveStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("EffectiveStats"))
local CatalogIndex = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local ModifierDefs = CatalogIndex.ModifierDefs
local MonsterDefs = CatalogIndex.MonsterDefs
local SummonDefs = CatalogIndex.SummonDefs
local SpellDefs = CatalogIndex.SpellDefs
local CardDefs = CatalogIndex.CardDefs
local ModifierRuntime = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Modifiers"):WaitForChild("Runtime"))
local ModifierEvaluator = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Modifiers"):WaitForChild("Evaluator"))

local HandService = require(script.Parent:WaitForChild("Cards"):WaitForChild("HandService"))
local CardManager = require(script.Parent:WaitForChild("Cards"):WaitForChild("CardManager"))
local SkillManager = require(script.Parent:WaitForChild("SkillManager"))
local BattleTargetResolver = require(script.Parent:WaitForChild("Targeting"):WaitForChild("TargetResolver"))
local SummonSwitchCooldown = require(script.Parent:WaitForChild("SummonSwitchCooldown"))
local GeneratorBuild = require(script.Parent:WaitForChild("Summons"):WaitForChild("GeneratorBuild"))
local EquipmentDefs = CatalogIndex.EquipmentDefs
local PlayerProfileSheet = require(script.Parent:WaitForChild("PlayerProfileSheet"))

type DamageVizPayload = {
	isCritical: boolean?,
}

local function fireBattleDamageViz(player: Player, target: string, amount: number, payload: DamageVizPayload?)
	if amount <= 0 then
		return
	end
	local ev = ReplicatedStorage:FindFirstChild("BattleDamageViz")
	if ev and ev:IsA("RemoteEvent") then
		local n = math.max(1, math.floor(amount + 0.5))
		ev:FireClient(player, target, n, payload)
	end
end

export type GeneratorRuntime = {
	generatorId: string,
	label: string,
	cycleDuration: number,
	poolDefIds: { string },
	progress01: number,
	armed: boolean,
}

export type EnemyKillRewardPayload = {
	contributorUserId: number?,
	monsterId: string,
	battleTargetId: string,
	goldMul: number,
	expMul: number,
}

export type BattleSession = {
	player: Player,
	battleSessionId: string,
	ownerKind: "player" | "party",
	ownerId: string,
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
	deliveryTurnOrder: { number },
	destroyed: boolean,
	--- Encounter targets (v2): one or more enemies with unique target ids.
	enemies: { Types.EnemySnapshot },
	enemyByTargetId: { [string]: Types.EnemySnapshot },
	summons: { Types.SummonSnapshot },
	summonById: { [string]: Types.SummonSnapshot },
	rosterSummonDefIds: { string },
	activeSummonEntityId: string?,
	benchSummonEntityIds: { string },
	switchEnergyCost: number,
	devBypassOwnership: boolean,
	ownedCardIdSet: any,
	spellCooldownUntil: { [string]: number },
	playerHpCurrent: number,
	playerHpMax: number,
	playerDefeated: boolean,
	monsterAtk: number,
	monsterAttackAnimationSec: number,
	monsterCritChance: number,
	monsterCritMultiplier: number,
	enemyPendingReleaseAtByTargetId: { [string]: number },
	rewardClaimedByTargetId: { [string]: boolean },
	onEnemyDefeated: ((EnemyKillRewardPayload) -> ())?,
	addEnemyTarget: (self: BattleSession, enemyRow: Types.EnemySnapshot) -> boolean,
}

local BattleSession = {}
BattleSession.__index = BattleSession
local DEFAULT_MONSTER_ATTACK_ANIMATION_SEC = 0.45
local PET_GENERATOR_ID = "pool_pet"
local CHARACTER_GENERATOR_ID = "pool_character"
local DEFAULT_SWITCH_ENERGY_COST = 1

--- Battle **open** only: fixed values so roster/switch logic and larger `handMax` never change this baseline.
local BATTLE_START_ENERGY = 3
local BATTLE_START_DRAW_COUNT = 4
--- Nominal chance each opening card is drawn from the summon (pet) pool vs character pool (PRD smooths streaks).
local OPENING_SUMMON_POOL_NOMINAL = 0.5

local function cloneCards(cards: { Types.CardInstance }): { Types.CardInstance }
	local out = table.create(#cards)
	for i, c in cards do
		local cardDef = CardDefs.get(c.defId)
		out[i] = {
			instanceId = c.instanceId,
			defId = c.defId,
			label = c.label,
			cost = c.cost,
			targetMode = if cardDef and typeof(cardDef.targetMode) == "string" then cardDef.targetMode else nil,
			sourceGeneratorId = c.sourceGeneratorId,
			summonOwnerEntityId = c.summonOwnerEntityId,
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

local function generatorPoolDefIds(generators: { GeneratorRuntime }, generatorId: string): { string }
	for _, g in generators do
		if g.generatorId == generatorId then
			return g.poolDefIds
		end
	end
	return {}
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
					durationSec = 0,
					source = ("equipment:%s"):format(equipmentId),
				})
			end
		end
	end
end

local function filterCharacterPool(
	mockSheet: PlayerProfileSheet.PlayerBattleSheet,
	allCardIds: { string }
): { string }
	local pool = mockSheet.characterPoolCardIds
	if not pool or #pool == 0 then
		pool = allCardIds
	end
	if mockSheet.devBypassOwnership then
		return pool
	end
	local owned = mockSheet.ownedCardIds
	if not owned or #owned == 0 then
		warn("[BattleSession] devBypassOwnership off but ownedCardIds empty; using full pool fallback")
		return allCardIds
	end
	local set = Sift.Set.fromArray(owned :: { any })
	local out: { string } = {}
	for _, id in pool do
		if Sift.Set.has(set, id) then
			table.insert(out, id)
		end
	end
	if #out == 0 then
		warn("[BattleSession] character pool empty after ownership filter; falling back to owned cards only")
		return table.clone(owned)
	end
	return out
end

--- Drops unknown ids (summon data can drift from CardDefs); keeps order, dedupes.
local function filterDefIdsToCatalog(
	catalog: { get: (string) -> any? },
	ids: { string },
	context: string
): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, id in ids do
		if type(id) ~= "string" or id == "" or seen[id] then
			continue
		end
		seen[id] = true
		if catalog.get(id) then
			table.insert(out, id)
		else
			warn(('[BattleSession] %s: skipped unknown card def "%s"'):format(context, id))
		end
	end
	return out
end

local function resolveRosterLoadout(mockSheet: PlayerProfileSheet.PlayerBattleSheet): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local source = mockSheet.summonLoadoutIds
	if source then
		for _, summonDefId in source do
			if type(summonDefId) == "string" and summonDefId ~= "" and not seen[summonDefId] then
				seen[summonDefId] = true
				table.insert(out, summonDefId)
				if #out >= 3 then
					break
				end
			end
		end
	end
	local active = mockSheet.activeSummonId
	if #out == 0 and type(active) == "string" and active ~= "" then
		table.insert(out, active)
	elseif type(active) == "string" and active ~= "" then
		local found = false
		for _, id in out do
			if id == active then
				found = true
				break
			end
		end
		if not found and #out < 3 then
			table.insert(out, 1, active)
			if #out > 3 then
				table.remove(out)
			end
		end
	end
	return out
end

local function rebuildBenchEntityIds(self: BattleSession)
	local nextBench: { string } = {}
	for _, row in self.summons do
		if row.summonEntityId ~= self.activeSummonEntityId then
			table.insert(nextBench, row.summonEntityId)
		end
	end
	self.benchSummonEntityIds = nextBench
end

local function refreshPetGeneratorFromActiveSummon(self: BattleSession)
	local activeEntityId = self.activeSummonEntityId
	if not activeEntityId then
		return
	end
	local activeRow = self.summonById[activeEntityId]
	if not activeRow then
		return
	end
	local sdef = SummonDefs.get(activeRow.summonDefId)
	if not sdef then
		return
	end
	for _, g in self.generators do
		if g.generatorId == PET_GENERATOR_ID then
			local nextCycle = (sdef :: any).defaultCycleDuration
			local nextPool = (sdef :: any).poolCardIds
			g.label = sdef.label
			g.cycleDuration = if type(nextCycle) == "number" and nextCycle > 0 then nextCycle else g.cycleDuration
			if type(nextPool) == "table" and #nextPool > 0 then
				local filtered = filterDefIdsToCatalog(self.catalog, nextPool, ('petGen refresh "%s"'):format(sdef.id))
				if #filtered > 0 then
					g.poolDefIds = filtered
				else
					warn(
						('[BattleSession] petGen refresh "%s": all pool ids invalid; falling back to full catalog'):format(
							sdef.id
						)
					)
					g.poolDefIds = filterDefIdsToCatalog(self.catalog, self.catalog.allDefIds(), "petGen catalog fallback")
				end
			end
			g.progress01 = 0
			g.armed = false
			break
		end
	end
end

local function currentActiveSummonDefId(self: BattleSession): string?
	local activeEntityId = self.activeSummonEntityId
	if not activeEntityId then
		return nil
	end
	local row = self.summonById[activeEntityId]
	if not row then
		return nil
	end
	return row.summonDefId
end

local function buildPoolSet(pool: { string }?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if pool then
		for _, defId in pool do
			out[defId] = true
		end
	end
	return out
end

function BattleSession.new(
	player: Player,
	catalog: any,
	mockSheet: PlayerProfileSheet.PlayerBattleSheet,
	opts: {
		battleSessionId: string,
		ownerKind: "player" | "party",
		ownerId: string,
		requestedPrimaryTargetId: string?,
		requestedPrimaryMonsterId: string?,
		requestedTargetIds: { string }?,
		seedHpByTargetId: { [string]: number }?,
		onEnemyDefeated: ((EnemyKillRewardPayload) -> ())?,
	}?
): BattleSession
	local now = Workspace:GetServerTimeNow()
	local handMax = EffectiveStats.effectiveHandMax(mockSheet.baseHandMax, mockSheet.extraHandMax)

	local characterPool = filterCharacterPool(mockSheet, catalog.allDefIds())
	if #characterPool == 0 then
		warn("[BattleSession] empty character pool; using catalog allDefIds")
		characterPool = catalog.allDefIds()
	end

	local rosterSummonDefIds = resolveRosterLoadout(mockSheet)
	local generatorSummonDefId = if #rosterSummonDefIds > 0 then rosterSummonDefIds[1] else mockSheet.activeSummonId
	local genConfigs = GeneratorBuild.build({
		activeSummonId = generatorSummonDefId,
		characterPoolCardIds = characterPool,
	})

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
	for _, instance in mockSheet.rewardModifierInstances do
		table.insert(rewardModifierInstances, {
			instanceId = instance.instanceId,
			modifierId = instance.modifierId,
			appliedAtServerTime = if instance.appliedAtServerTime > 0 then instance.appliedAtServerTime else now,
			durationSec = instance.durationSec,
			source = instance.source,
		})
	end
	appendModifierInstancesFromEquipment(rewardModifierInstances, mockSheet.equippedEquipmentIds, now)

	local function enemyCombatModifierRows(): { { stat: string, op: string, value: number } }
		local out: { { stat: string, op: string, value: number } } = {}
		for _, instance in rewardModifierInstances do
			if not ModifierRuntime.isExpired(instance, now) then
				local def = ModifierDefs.get(instance.modifierId)
				if def and def.scope == "enemyMonster" and def.kind ~= "shield" then
					table.insert(out, { stat = def.stat, op = def.op, value = def.value })
				end
			end
		end
		return out
	end

	local function sumStartingEnemyShield(): number
		local total = 0
		for _, instance in rewardModifierInstances do
			if not ModifierRuntime.isExpired(instance, now) then
				local def = ModifierDefs.get(instance.modifierId)
				if def and def.scope == "enemyMonster" and def.kind == "shield" then
					total += def.value
				end
			end
		end
		return total
	end

	local monsterDef = MonsterDefs.get(mockSheet.encounterMonsterId)
	if not monsterDef then
		error(('[BattleSession] Unknown encounterMonsterId "%s"'):format(mockSheet.encounterMonsterId), 0)
	end
	local enemyRows = enemyCombatModifierRows()
	local baseCombat = { hp = monsterDef.baseHp, atk = monsterDef.baseAtk }
	local eff = ModifierEvaluator.evaluate(baseCombat, enemyRows)
	local hpMax = math.max(1, eff.hp)
	local monsterAtk = math.max(0, eff.atk)
	local actionCd = math.max(0.5, monsterDef.actionCooldownSec)
	local attackAnimSec = if typeof(monsterDef.attackAnimationSec) == "number" and monsterDef.attackAnimationSec >= 0
		then monsterDef.attackAnimationSec
		else DEFAULT_MONSTER_ATTACK_ANIMATION_SEC
	local monsterCritChance = math.clamp(
		if typeof(monsterDef.critChance) == "number" then monsterDef.critChance else 0,
		0,
		1
	)
	local monsterCritMultiplier = math.max(
		1,
		if typeof(monsterDef.critMultiplier) == "number" then monsterDef.critMultiplier else 1.5
	)
	local playerHpMax = math.max(1, mockSheet.playerBattleHpMax)
	local seededPlayerHp = if typeof(mockSheet.playerBattleHpCurrent) == "number" then mockSheet.playerBattleHpCurrent else playerHpMax
	local playerHpCurrent = math.clamp(seededPlayerHp, 0, playerHpMax)
	local ownedSet = nil
	if not mockSheet.devBypassOwnership and mockSheet.ownedCardIds and #mockSheet.ownedCardIds > 0 then
		ownedSet = Sift.Set.fromArray(mockSheet.ownedCardIds :: { any })
	end

	local requestedPrimaryTargetId = if opts then opts.requestedPrimaryTargetId else nil
	local requestedPrimaryMonsterId = if opts then opts.requestedPrimaryMonsterId else nil
	local useRequested = requestedPrimaryTargetId ~= nil
		and requestedPrimaryTargetId ~= ""
		and (requestedPrimaryMonsterId == nil or requestedPrimaryMonsterId == "" or requestedPrimaryMonsterId == monsterDef.id)
	local shield0 = sumStartingEnemyShield()
	local seededHpByTargetId = if opts and opts.seedHpByTargetId then opts.seedHpByTargetId else {}
	local requestedIds = if opts and opts.requestedTargetIds then opts.requestedTargetIds else {}
	local targetIds: { string } = {}
	local seenIds: { [string]: boolean } = {}
	local function pushTargetId(id: string?)
		if not id or id == "" or seenIds[id] then
			return
		end
		seenIds[id] = true
		table.insert(targetIds, id)
	end
	if useRequested then
		pushTargetId(requestedPrimaryTargetId)
	end
	for _, id in requestedIds do
		pushTargetId(id)
	end
	if #targetIds == 0 then
		pushTargetId(("bt_%s"):format(HttpService:GenerateGUID(false)))
	end

	local enemies: { Types.EnemySnapshot } = table.create(#targetIds)
	local enemyByTargetId: { [string]: Types.EnemySnapshot } = {}
	for _, tid in targetIds do
		local seededHp = seededHpByTargetId[tid]
		local hpCurrent = if typeof(seededHp) == "number" then math.clamp(seededHp, 0, hpMax) else hpMax
		local enemyRow: Types.EnemySnapshot = {
			battleTargetId = tid,
			displayName = monsterDef.label,
			monsterId = monsterDef.id,
			hpCurrent = hpCurrent,
			hpMax = hpMax,
			shieldCurrent = shield0,
			shieldMax = shield0,
			actionCooldownSec = actionCd,
			-- nextActionServerTime marks cooldown completion (attack charge starts after this).
			nextActionServerTime = now + actionCd,
		}
		table.insert(enemies, enemyRow)
		enemyByTargetId[tid] = enemyRow
	end

	local summons: { Types.SummonSnapshot } = {}
	local summonById: { [string]: Types.SummonSnapshot } = {}
	local activeSummonEntityId: string? = nil
	local preferredActiveDefId = generatorSummonDefId
	for _, summonDefId in rosterSummonDefIds do
		local sdef = SummonDefs.get(summonDefId)
		if sdef then
			local hpM = (sdef :: any).combatHpMax
			local hpMax = if type(hpM) == "number" then math.max(1, math.floor(hpM)) else 100
			local inn = (sdef :: any).innateAbilityId
			local innateAbilityId = if type(inn) == "string" and inn ~= "" then inn else nil
			local sumId = ("sum_%s"):format(HttpService:GenerateGUID(false))
			local row: Types.SummonSnapshot = {
				summonEntityId = sumId,
				ownerUserId = player.UserId,
				summonDefId = sdef.id,
				label = sdef.label,
				hpCurrent = hpMax,
				hpMax = hpMax,
				innateAbilityId = innateAbilityId,
			}
			table.insert(summons, row)
			summonById[sumId] = row
			if not activeSummonEntityId and sdef.id == preferredActiveDefId then
				activeSummonEntityId = sumId
			end
		end
	end
	if not activeSummonEntityId and #summons > 0 then
		activeSummonEntityId = summons[1].summonEntityId
	end

	local self = setmetatable({
		player = player,
		battleSessionId = if opts and opts.battleSessionId ~= "" then opts.battleSessionId else ("bs_%s"):format(HttpService:GenerateGUID(false)),
		ownerKind = if opts then opts.ownerKind else "player",
		ownerId = if opts then opts.ownerId else tostring(player.UserId),
		seq = 0,
		drawWave = 0,
		hand = HandService.new(handMax),
		catalog = catalog,
		currentEnergy = BATTLE_START_ENERGY,
		maxEnergy = mockSheet.maxEnergy,
		regenPeriod = mockSheet.regenPeriod,
		nextEnergyServerTime = 0,
		rewardModifierInstances = rewardModifierInstances,
		generators = generators,
		deliveryTurnOrder = deliveryTurnOrder,
		destroyed = false,
		enemies = enemies,
		enemyByTargetId = enemyByTargetId,
		summons = summons,
		summonById = summonById,
		rosterSummonDefIds = rosterSummonDefIds,
		activeSummonEntityId = activeSummonEntityId,
		benchSummonEntityIds = {},
		switchEnergyCost = DEFAULT_SWITCH_ENERGY_COST,
		devBypassOwnership = mockSheet.devBypassOwnership,
		ownedCardIdSet = ownedSet,
		spellCooldownUntil = {},
		playerHpCurrent = playerHpCurrent,
		playerHpMax = playerHpMax,
		playerDefeated = false,
		monsterAtk = monsterAtk,
		monsterAttackAnimationSec = attackAnimSec,
		monsterCritChance = monsterCritChance,
		monsterCritMultiplier = monsterCritMultiplier,
		enemyPendingReleaseAtByTargetId = {},
		rewardClaimedByTargetId = {},
		onEnemyDefeated = if opts then opts.onEnemyDefeated else nil,
	}, BattleSession)
	rebuildBenchEntityIds(self)
	refreshPetGeneratorFromActiveSummon(self)

	self:_fillOpeningHand()
	self.seq += 1
	self:_scheduleEnergyRegenIfNeeded()
	return self :: any
end

function BattleSession:getRewardMultipliers(): { goldGain: number, expGain: number }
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

local function buildSpellCooldownSnapshot(self: BattleSession): { Types.SpellCooldownRow }
	local now = Workspace:GetServerTimeNow()
	local rows: { Types.SpellCooldownRow } = {}
	for _, def in SpellDefs.DEFS do
		local untilT = self.spellCooldownUntil[def.id]
		if untilT and untilT > now then
			table.insert(rows, {
				spellId = def.id,
				cooldownEndsAtServerTime = untilT,
			})
		end
	end
	return rows
end

local function getPrimaryEnemy(self: BattleSession): Types.EnemySnapshot?
	return self.enemies[1]
end

local function getFirstAliveEnemy(self: BattleSession): Types.EnemySnapshot?
	for _, e in self.enemies do
		if e.hpCurrent > 0 then
			return e
		end
	end
	return nil
end

local function parseAllowedKindsFromTargetMode(targetMode: any): { [string]: boolean }?
	if typeof(targetMode) ~= "string" or targetMode == "" then
		return nil
	end
	local normalized = string.lower(string.gsub(targetMode, "%s+", ""))
	local allowed: { [string]: boolean } = {}
	if string.find(normalized, "enemy", 1, true) then
		allowed.enemy = true
	end
	if string.find(normalized, "all", 1, true) then
		allowed.ally = true
	end
	if string.find(normalized, "self", 1, true) then
		allowed.self = true
	end
	if string.find(normalized, "free", 1, true) then
		allowed.free = true
	end
	if next(allowed) == nil then
		return nil
	end
	return allowed
end

function BattleSession:isCleared(): boolean
	for _, e in self.enemies do
		if e.hpCurrent > 0 then
			return false
		end
	end
	return #self.enemies > 0
end

function BattleSession:addEnemyTarget(enemyRow: Types.EnemySnapshot): boolean
	if self.enemyByTargetId[enemyRow.battleTargetId] ~= nil then
		return false
	end
	table.insert(self.enemies, enemyRow)
	self.enemyByTargetId[enemyRow.battleTargetId] = enemyRow
	self.seq += 1
	return true
end

function BattleSession:_fillOpeningHand()
	local rawUnion = buildUnionPool(self.generators)
	local fallbackUnion = filterDefIdsToCatalog(self.catalog, rawUnion, "openingHand union")
	local charPool = filterDefIdsToCatalog(
		self.catalog,
		generatorPoolDefIds(self.generators, CHARACTER_GENERATOR_ID),
		"openingHand char"
	)
	local petPool = filterDefIdsToCatalog(
		self.catalog,
		generatorPoolDefIds(self.generators, PET_GENERATOR_ID),
		"openingHand pet"
	)
	local charSet: { [string]: boolean } = {}
	local petSet: { [string]: boolean } = {}
	for _, g in self.generators do
		if g.generatorId == CHARACTER_GENERATOR_ID then
			charSet = buildPoolSet(g.poolDefIds)
		elseif g.generatorId == PET_GENERATOR_ID then
			petSet = buildPoolSet(g.poolDefIds)
		end
	end
	local prd = if #charPool > 0 and #petPool > 0 then PrdCoin.new(OPENING_SUMMON_POOL_NOMINAL) else nil
	local fromChar, fromPet = 0, 0
	local toDeal = math.min(BATTLE_START_DRAW_COUNT, self.hand.handMax)
	local nilCreates = 0
	local attempts = 0
	local maxAttempts = math.max(toDeal * 8, 32)
	while #self.hand.cards < toDeal and self.hand:emptySlots() > 0 and attempts < maxAttempts do
		attempts += 1
		local usePet: boolean
		if #petPool == 0 and #charPool == 0 then
			break
		elseif #petPool == 0 then
			usePet = false
		elseif #charPool == 0 then
			usePet = true
		else
			usePet = prd ~= nil and PrdCoin.roll(prd)
		end
		local sourcePool = if usePet then petPool else charPool
		if #sourcePool == 0 then
			sourcePool = if usePet then charPool else petPool
			usePet = not usePet
		end
		if #sourcePool == 0 then
			sourcePool = fallbackUnion
		end
		if #sourcePool == 0 then
			sourcePool = filterDefIdsToCatalog(self.catalog, self.catalog.allDefIds(), "openingHand catalog fallback")
		end
		if #sourcePool == 0 then
			warn("[BattleSession] openingHand: no drawable card defs (empty catalog?)")
			break
		end
		local defId = CardManager.pickRandomDefId(sourcePool)
		if not defId then
			warn("[BattleSession] openingHand: pickRandomDefId returned nil (empty pool during deal)")
			break
		end
		local inPet = petSet[defId] == true
		local inChar = charSet[defId] == true
		if sourcePool == petPool then
			fromPet += 1
		elseif sourcePool == charPool then
			fromChar += 1
		else
			-- Union / full-catalog fallback: attribute count by membership.
			if inPet and not inChar then
				fromPet += 1
			else
				fromChar += 1
			end
		end
		local meta: { sourceGeneratorId: string?, summonOwnerEntityId: string? }
		if sourcePool == petPool then
			-- Chosen summon pool for this draw: tag as pet for UI + switch, even if def also exists in character pool.
			meta = { sourceGeneratorId = PET_GENERATOR_ID, summonOwnerEntityId = self.activeSummonEntityId }
		elseif sourcePool == charPool then
			meta = { sourceGeneratorId = CHARACTER_GENERATOR_ID, summonOwnerEntityId = nil }
		else
			-- Union / full-catalog fallback only: infer by membership (overlap → character).
			if inPet and not inChar then
				meta = { sourceGeneratorId = PET_GENERATOR_ID, summonOwnerEntityId = self.activeSummonEntityId }
			elseif inChar and not inPet then
				meta = { sourceGeneratorId = CHARACTER_GENERATOR_ID, summonOwnerEntityId = nil }
			elseif inPet and inChar then
				meta = { sourceGeneratorId = CHARACTER_GENERATOR_ID, summonOwnerEntityId = nil }
			else
				meta = { sourceGeneratorId = CHARACTER_GENERATOR_ID, summonOwnerEntityId = nil }
			end
		end
		local card = CardManager.createInstanceFromDef(self.catalog, defId, meta)
		if not card then
			nilCreates += 1
			warn(('[BattleSession] openingHand: createInstanceFromDef nil for "%s" (unexpected after filter)'):format(defId))
			continue
		end
		if not self.hand:tryAddOne(card) then
			if RunService:IsStudio() then
				print("[BattleSession] openingHand: tryAddOne failed (hand full?)")
			end
			break
		end
	end
	if attempts >= maxAttempts and #self.hand.cards < toDeal then
		warn(
			("[BattleSession] openingHand: hit maxAttempts=%d (possible infinite-miss loop) got=%d want=%d"):format(
				maxAttempts,
				#self.hand.cards,
				toDeal
			)
		)
	end
	local got = #self.hand.cards
	if toDeal > 0 and got < toDeal then
		warn(
			("[BattleSession] openingHand SHORT want=%d got=%d handMax=%d charPool=%d petPool=%d rawUnion=%d nilCreates=%d attempts=%d session=%s"):format(
				toDeal,
				got,
				self.hand.handMax,
				#charPool,
				#petPool,
				#rawUnion,
				nilCreates,
				attempts,
				self.battleSessionId
			)
		)
	elseif RunService:IsStudio() and toDeal > 0 then
		local taggedPet, taggedChar = 0, 0
		for _, c in self.hand.cards do
			if c.sourceGeneratorId == PET_GENERATOR_ID then
				taggedPet += 1
			else
				taggedChar += 1
			end
		end
		print(
			("[BattleSession] openingHand ok want=%d got=%d branchChar=%d branchPet=%d taggedChar=%d taggedPet=%d charPool=%d petPool=%d session=%s"):format(
				toDeal,
				got,
				fromChar,
				fromPet,
				taggedChar,
				taggedPet,
				#charPool,
				#petPool,
				self.battleSessionId
			)
		)
	end
end

function BattleSession:destroy()
	self.destroyed = true
end

function BattleSession:buildSnapshot(): Types.BattleStatePayload
	local switchCooldownRemaining = SummonSwitchCooldown.remainingSec(self.player)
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

	local mult = self:getRewardMultipliers()
	local spellRows = buildSpellCooldownSnapshot(self)
	local primary = getPrimaryEnemy(self)

	return {
		battleSessionId = self.battleSessionId,
		ownerKind = self.ownerKind,
		ownerId = self.ownerId,
		seq = self.seq,
		handMax = self.hand.handMax,
		cards = cloneCards(self.hand.cards),
		energyCurrent = self.currentEnergy,
		energyMax = self.maxEnergy,
		nextEnergyServerTime = self.nextEnergyServerTime,
		regenPeriod = self.regenPeriod,
		wheels = wheels,
		drawWave = self.drawWave,
		enemies = self.enemies,
		monsterPreview = if primary
			then {
				battleTargetId = primary.battleTargetId,
				displayName = primary.displayName,
				monsterId = primary.monsterId,
				hpCurrent = primary.hpCurrent,
				hpMax = primary.hpMax,
				shieldCurrent = primary.shieldCurrent,
				shieldMax = primary.shieldMax,
				actionCooldownSec = primary.actionCooldownSec,
				nextActionServerTime = primary.nextActionServerTime,
			}
			else nil,
		playerHpCurrent = self.playerHpCurrent,
		playerHpMax = self.playerHpMax,
		rewardPreview = {
			goldGainMul = mult.goldGain,
			expGainMul = mult.expGain,
		},
		spellCooldowns = if #spellRows > 0 then spellRows else nil,
		summons = if #self.summons > 0 then self.summons else nil,
		summonRoster = {
			rosterSummonDefIds = self.rosterSummonDefIds,
			activeSummonEntityId = self.activeSummonEntityId,
			benchSummonEntityIds = self.benchSummonEntityIds,
			switchCooldownRemaining = switchCooldownRemaining,
			switchEnergyCost = self.switchEnergyCost,
		},
	}
end

function BattleSession:_tickSummonInnates(dt: number)
	if #self.summons == 0 then
		return
	end
	local bumped = false
	for _, sum in self.summons do
		if sum.hpCurrent <= 0 or sum.hpCurrent >= sum.hpMax then
			continue
		end
		local def = SummonDefs.get(sum.summonDefId)
		if not def then
			continue
		end
		local rate = (def :: any).innateRegenPerSec
		if type(rate) ~= "number" or rate <= 0 then
			continue
		end
		local beforeI = math.floor(sum.hpCurrent)
		sum.hpCurrent = math.min(sum.hpMax, sum.hpCurrent + rate * dt)
		if math.floor(sum.hpCurrent) ~= beforeI then
			bumped = true
		end
	end
	if bumped then
		self.seq += 1
	end
end

function BattleSession:_scheduleEnergyRegenIfNeeded()
	if self.currentEnergy >= self.maxEnergy then
		self.nextEnergyServerTime = 0
		return
	end
	local now = Workspace:GetServerTimeNow()
	self.nextEnergyServerTime = now + self.regenPeriod
end

function BattleSession:_energyTick()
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

function BattleSession:_deliverArmedGenerator(g: GeneratorRuntime): boolean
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
	card.sourceGeneratorId = g.generatorId
	if g.generatorId == PET_GENERATOR_ID then
		card.summonOwnerEntityId = self.activeSummonEntityId
	end
	if not self.hand:tryAddOne(card) then
		return false
	end
	g.armed = false
	g.progress01 = 0
	self.seq += 1
	return true
end

function BattleSession:_advanceGenerator(g: GeneratorRuntime, dt: number)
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

function BattleSession:_deliverOneFromTurnQueue(): boolean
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

function BattleSession:_monsterCombatTick()
	if self.playerDefeated or self.destroyed then
		return
	end
	if self.playerHpCurrent <= 0 then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local attacked = false
	for _, enemy in self.enemies do
		if enemy.hpCurrent <= 0 then
			self.enemyPendingReleaseAtByTargetId[enemy.battleTargetId] = nil
			continue
		end
		local targetId = enemy.battleTargetId
		local pendingReleaseAt = self.enemyPendingReleaseAtByTargetId[targetId]
		if pendingReleaseAt then
			if now < pendingReleaseAt then
				continue
			end
			local isCrit = self.monsterCritChance > 0 and math.random() < self.monsterCritChance
			local hit = if isCrit then math.floor(self.monsterAtk * self.monsterCritMultiplier + 0.5) else self.monsterAtk
			local hpBefore = self.playerHpCurrent
			self.playerHpCurrent = math.max(0, self.playerHpCurrent - hit)
			local dealt = hpBefore - self.playerHpCurrent
			fireBattleDamageViz(self.player, "player", dealt, { isCritical = isCrit })
			self.enemyPendingReleaseAtByTargetId[targetId] = nil
			-- Cooldown starts only after charge/release completes.
			enemy.nextActionServerTime = now + enemy.actionCooldownSec
			attacked = attacked or dealt > 0
			if self.playerHpCurrent <= 0 then
				self.playerDefeated = true
				break
			end
		elseif now >= enemy.nextActionServerTime then
			-- Cooldown filled: begin attack charge/release phase.
			self.enemyPendingReleaseAtByTargetId[targetId] = now + self.monsterAttackAnimationSec
		end
	end
	if attacked then
		self.seq += 1
	end
end

function BattleSession:update(dt: number)
	if self.destroyed then
		return
	end
	self:_energyTick()
	self:_tickSummonInnates(dt)
	self:_monsterCombatTick()
	for _, g in self.generators do
		self:_advanceGenerator(g, dt)
	end
	self:_deliverOneFromTurnQueue()
end

export type PlayResult = { ok: boolean, reason: string? }

function BattleSession:trySwitchSummon(targetSummonEntityId: string): PlayResult
	if type(targetSummonEntityId) ~= "string" or targetSummonEntityId == "" then
		return { ok = false, reason = "bad_switch_payload" }
	end
	if self.playerDefeated or self.playerHpCurrent <= 0 then
		return { ok = false, reason = "player_defeated" }
	end
	if self.activeSummonEntityId == targetSummonEntityId then
		return { ok = false, reason = "already_active" }
	end
	local targetRow = self.summonById[targetSummonEntityId]
	if not targetRow then
		return { ok = false, reason = "summon_not_found" }
	end
	if targetRow.hpCurrent <= 0 then
		return { ok = false, reason = "summon_unavailable" }
	end
	if self.currentEnergy < self.switchEnergyCost then
		return { ok = false, reason = "not_enough_energy_for_switch" }
	end

	local oldActiveEntityId = self.activeSummonEntityId

	self.currentEnergy -= self.switchEnergyCost
	self.activeSummonEntityId = targetSummonEntityId
	rebuildBenchEntityIds(self)
	refreshPetGeneratorFromActiveSummon(self)

	--- Only cards tied to the outgoing active summon (exact count = redraw from new summon pool).
	local removedCount = 0
	do
		local kept: { Types.CardInstance } = {}
		for _, card in self.hand.cards do
			local ownedByOldActive = oldActiveEntityId ~= nil and card.summonOwnerEntityId == oldActiveEntityId
			if ownedByOldActive then
				removedCount += 1
			else
				table.insert(kept, card)
			end
		end
		self.hand.cards = kept
	end

	if removedCount > 0 then
		local activeDefId = currentActiveSummonDefId(self)
		local activeDef = if activeDefId then SummonDefs.get(activeDefId) else nil
		local rawPool = if activeDef and type((activeDef :: any).poolCardIds) == "table" then (activeDef :: any).poolCardIds else nil
		local activePool = if rawPool and #rawPool > 0
			then filterDefIdsToCatalog(self.catalog, rawPool, ("switch redraw %s"):format(activeDefId or "?"))
			else nil
		if rawPool and #rawPool > 0 and (not activePool or #activePool == 0) then
			warn(
				('[BattleSession] switch redraw: summon "%s" pool had no valid catalog defs'):format(activeDefId or "?")
			)
		end
		if activePool and #activePool > 0 then
			for _ = 1, removedCount do
				if self.hand:emptySlots() <= 0 then
					break
				end
				local defId = CardManager.pickRandomDefId(activePool)
				if not defId then
					break
				end
				local card = CardManager.createInstanceFromDef(self.catalog, defId, {
					sourceGeneratorId = PET_GENERATOR_ID,
					summonOwnerEntityId = self.activeSummonEntityId,
				})
				if not card or not self.hand:tryAddOne(card) then
					break
				end
			end
		end
	end

	self:_scheduleEnergyRegenIfNeeded()
	self.seq += 1
	return { ok = true }
end

--- Total effective damage applied to one target (shield absorption + HP lost).
function BattleSession:_applyDamageToTarget(target: Types.EnemySnapshot, rawDamage: number): number
	local incoming = math.max(0, rawDamage)
	if incoming <= 0 then
		return 0
	end
	local totalApplied = 0
	local dmg = incoming
	if target.shieldCurrent > 0 then
		local absorb = math.min(target.shieldCurrent, dmg)
		target.shieldCurrent -= absorb
		dmg -= absorb
		totalApplied += absorb
	end
	if dmg > 0 then
		local hpBefore = target.hpCurrent
		target.hpCurrent = math.max(0, target.hpCurrent - dmg)
		totalApplied += hpBefore - target.hpCurrent
	end
	return totalApplied
end

function BattleSession:_maybeDispatchEnemyKill(target: Types.EnemySnapshot, contributorUserId: number?)
	if target.hpCurrent > 0 then
		return
	end
	if self.rewardClaimedByTargetId[target.battleTargetId] then
		return
	end
	self.rewardClaimedByTargetId[target.battleTargetId] = true
	local cb = self.onEnemyDefeated
	if not cb then
		return
	end
	local mult = self:getRewardMultipliers()
	cb({
		contributorUserId = contributorUserId,
		monsterId = target.monsterId,
		battleTargetId = target.battleTargetId,
		goldMul = mult.goldGain,
		expMul = mult.expGain,
	})
end

function BattleSession:tryPlayCard(
	instanceId: string,
	targetRequestRaw: any,
	contributorUserId: number?,
	sourcePlayer: Player?,
	participantSet: { [Player]: boolean }?
): PlayResult
	local card = self.hand:findByInstanceId(instanceId)
	if not card then
		return { ok = false, reason = "not_in_hand" }
	end
	if self.playerDefeated or self.playerHpCurrent <= 0 then
		return { ok = false, reason = "player_defeated" }
	end
	if self.currentEnergy < card.cost then
		return { ok = false, reason = "not_enough_energy" }
	end

	if not self.devBypassOwnership and self.ownedCardIdSet then
		if not Sift.Set.has(self.ownedCardIdSet, card.defId) then
			return { ok = false, reason = "card_not_owned" }
		end
	end

	local cardDef = CardDefs.get(card.defId)
	local isSkillCard = SkillManager.canHandleCard(cardDef)
	local targetRequest = BattleTargetResolver.normalizeRequest(targetRequestRaw)
	if not targetRequest then
		return { ok = false, reason = "bad_target_payload" }
	end
	local actor = if sourcePlayer then sourcePlayer else self.player
	local allowKinds = if cardDef then parseAllowedKindsFromTargetMode((cardDef :: any).targetMode) else nil
	if not isSkillCard then
		allowKinds = { enemy = true }
	end
	local resolveParams = {
		session = self,
		sourcePlayer = actor,
		targetRequest = targetRequest,
		participantSet = participantSet,
		allowKinds = allowKinds,
	}
	local resolvedTarget = BattleTargetResolver.resolve(resolveParams)
	if not resolvedTarget then
		return { ok = false, reason = "bad_target" }
	end
	local target = resolvedTarget.enemySnapshot

	if isSkillCard and cardDef then
		local requestedSkillTargetId: string? = nil
		if target then
			requestedSkillTargetId = target.battleTargetId
		elseif resolvedTarget.summonEntityId then
			requestedSkillTargetId = resolvedTarget.summonEntityId
		end
		SkillManager.playCardSkill(self, cardDef, {
			player = self.player,
			battleSessionId = self.battleSessionId,
			requestedTargetId = requestedSkillTargetId,
			resolvedTarget = resolvedTarget,
		})
	else
		if not target then
			return { ok = false, reason = "bad_target" }
		end
		local damage = if cardDef and cardDef.damage ~= nil then cardDef.damage else 12 + card.cost * 15
		local dealt = self:_applyDamageToTarget(target, damage)
		fireBattleDamageViz(self.player, target.battleTargetId, dealt)
		if target.hpCurrent <= 0 then
			self:_maybeDispatchEnemyKill(target, contributorUserId)
		end
	end

	self.currentEnergy -= card.cost
	self.hand:removeByInstanceId(instanceId)
	self.seq += 1
	self:_scheduleEnergyRegenIfNeeded()
	self:_deliverOneFromTurnQueue()

	return { ok = true }
end

function BattleSession:tryCastSpell(spellId: string, contributorUserId: number?): PlayResult
	local def = SpellDefs.get(spellId)
	if not def then
		return { ok = false, reason = "unknown_spell" }
	end
	if self.playerDefeated or self.playerHpCurrent <= 0 then
		return { ok = false, reason = "player_defeated" }
	end
	local now = Workspace:GetServerTimeNow()
	local untilT = self.spellCooldownUntil[spellId]
	if untilT and now < untilT then
		return { ok = false, reason = "spell_on_cooldown" }
	end
	local target = getFirstAliveEnemy(self)
	if not target or target.hpCurrent <= 0 then
		return { ok = false, reason = "target_dead" }
	end

	self.spellCooldownUntil[spellId] = now + def.cooldownSec
	local dealt = self:_applyDamageToTarget(target, def.potency)
	fireBattleDamageViz(self.player, target.battleTargetId, dealt)
	if target.hpCurrent <= 0 then
		self:_maybeDispatchEnemyKill(target, contributorUserId)
	end
	self.seq += 1

	return { ok = true }
end

return BattleSession
