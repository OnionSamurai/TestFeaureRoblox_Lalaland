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
local ParticipantState = require(script.Parent:WaitForChild("PlayerBattleParticipantState"))
local SummonSwitchCooldown = require(script.Parent:WaitForChild("SummonSwitchCooldown"))
local BattleStateManager = require(script.Parent:WaitForChild("StateManager"):WaitForChild("StateManager"))
local SummonSwitchingProfile =
	require(script.Parent:WaitForChild("StateManager"):WaitForChild("domains"):WaitForChild("SwitchingProfile"))
local GeneratorBuild = require(script.Parent:WaitForChild("Summons"):WaitForChild("GeneratorBuild"))
local EquipmentDefs = CatalogIndex.EquipmentDefs
local PlayerProfileSheet = require(script.Parent:WaitForChild("PlayerProfileSheet"))
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))

type DamageVizPayload = {
	isCritical: boolean?,
	battleSessionId: string?,
	--- Battle owner (player HP); clients use this so witnesses spawn numbers on the correct character/orb.
	recipientUserId: number?,
}

type PendingEnemyAttack = {
	releaseAt: number,
	lockedTargetKind: "summon" | "player" | "miss",
	lockedSummonEntityId: string?,
	lockedAtServerTime: number,
}

local function fireBattleDamageViz(battleSessionId: string, target: string, amount: number, payload: DamageVizPayload?)
	if amount <= 0 then
		return
	end
	local ev = ReplicatedStorage:FindFirstChild("BattleDamageViz")
	if ev and ev:IsA("RemoteEvent") then
		local n = math.max(1, math.floor(amount + 0.5))
		local out: DamageVizPayload = { battleSessionId = battleSessionId }
		if payload then
			out.isCritical = payload.isCritical
			if typeof(payload.recipientUserId) == "number" then
				out.recipientUserId = payload.recipientUserId
			end
		end
		ev:FireAllClients(target, n, out)
	end
end

export type GeneratorRuntime = {
	generatorId: string,
	label: string,
	cycleDuration: number,
	poolDefIds: { string },
	progress01: number,
	armed: boolean,
	--- For summon-scoped generators (pool_pet): active owner at the time this context was armed/refreshed.
	ownerSummonEntityId: string?,
	--- Monotonic switch order token to prevent stale post-switch deliveries.
	ownerSwitchSeq: number?,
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
	switchSeq: number,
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
	enemyPendingAttackByTargetId: { [string]: PendingEnemyAttack },
	rewardClaimedByTargetId: { [string]: boolean },
	onEnemyDefeated: ((EnemyKillRewardPayload) -> ())?,
	addEnemyTarget: (self: BattleSession, enemyRow: Types.EnemySnapshot) -> boolean,
}

local BattleSession = {}
BattleSession.__index = BattleSession
local Log = DebugLog.scope("BattleSession")
local DEFAULT_MONSTER_ATTACK_ANIMATION_SEC = 0.45
local PET_GENERATOR_ID = "pool_pet"
local CHARACTER_GENERATOR_ID = "pool_character"
local DEFAULT_SWITCH_ENERGY_COST = 1
local REDIRECT_LOCK_VALID = "locked_target_valid"
local REDIRECT_LOCKED_INVALID_TO_ACTIVE = "locked_invalid_redirect_active_summon"
local REDIRECT_LOCKED_INVALID_TO_PLAYER = "locked_invalid_redirect_player"
local REDIRECT_LOCKED_INVALID_MISS = "locked_invalid_redirect_miss"
local REDIRECT_PLAYER_INVALID_TO_ACTIVE = "locked_player_invalid_redirect_active_summon"
local REDIRECT_PLAYER_INVALID_MISS = "locked_player_invalid_redirect_miss"
local REDIRECT_MISS_TO_ACTIVE = "locked_miss_redirect_active_summon"
local REDIRECT_MISS_TO_PLAYER = "locked_miss_redirect_player"
local REDIRECT_MISS_STAYS_MISS = "locked_miss_redirect_miss"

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
		Log:warn("characterPoolFallback", "Ownership filter skipped because owned card ids are empty")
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
		Log:warn("characterPoolFallback", "Character pool empty after ownership filter; falling back to owned cards")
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
			Log:warn("catalogDefMissing", "Skipped unknown card definition while filtering", {
				context = context,
				cardDefId = id,
			})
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
		if row.hpCurrent > 0 and row.summonEntityId ~= self.activeSummonEntityId then
			table.insert(nextBench, row.summonEntityId)
		end
	end
	self.benchSummonEntityIds = nextBench
end

--- No living companion: pet wheel stops and queued pet draws are cleared (matches character-only pacing for the rest of the fight).
local function stallPetGeneratorWithNoCompanion(self: BattleSession)
	for _, g in self.generators do
		if g.generatorId == PET_GENERATOR_ID then
			g.armed = false
			g.progress01 = 0
			g.ownerSummonEntityId = nil
			g.ownerSwitchSeq = nil
			break
		end
	end
end

--- Drop `pool_pet` cards — when every summon row is dead, hand is character-only until the session ends or design adds revival.
local function purgePetPoolCardsFromHand(self: BattleSession): number
	local kept: { Types.CardInstance } = {}
	local removed = 0
	for _, c in self.hand.cards do
		if c.sourceGeneratorId == PET_GENERATOR_ID then
			removed += 1
		else
			table.insert(kept, c)
		end
	end
	self.hand.cards = kept
	return removed
end

--- Roster exhausted (all summons at 0 HP): clear orb target, wipe pet cards / pet generator pacing in-session.
local function collapseHandAndGeneratorsAfterAllSummonsDown(self: BattleSession)
	local hadActiveSlot = self.activeSummonEntityId ~= nil
	local removedCards = purgePetPoolCardsFromHand(self)
	self.activeSummonEntityId = nil
	stallPetGeneratorWithNoCompanion(self)
	rebuildBenchEntityIds(self)
	if hadActiveSlot then
		self._deferOrbSync = "quiet"
	end
	if hadActiveSlot or removedCards > 0 then
		self.seq += 1
	end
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
					Log:warn("petGeneratorFallback", "Pet generator pool had no valid defs; using catalog fallback", {
						summonDefId = sdef.id,
						sessionId = self.battleSessionId,
					})
					g.poolDefIds = filterDefIdsToCatalog(self.catalog, self.catalog.allDefIds(), "petGen catalog fallback")
				end
			end
			g.progress01 = 0
			g.armed = false
			g.ownerSummonEntityId = activeEntityId
			g.ownerSwitchSeq = self.switchSeq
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

local function hasAliveSummon(self: BattleSession): boolean
	for _, sum in self.summons do
		if sum.hpCurrent > 0 then
			return true
		end
	end
	return false
end

local function battleHasSummonCombatants(self: BattleSession): boolean
	return #self.summons > 0
end

local function syncPlayerDefeatedFromHp(self: BattleSession)
	if self.playerHpCurrent <= 0 then
		self.playerDefeated = true
	end
	--- Summons can all be downed; the player keeps fighting until **player** HP hits 0 (`playerDefeated`).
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
		Log:warn("characterPoolFallback", "Character pool empty; using full catalog")
		characterPool = catalog.allDefIds()
	end

	local rosterSummonDefIds = resolveRosterLoadout(mockSheet)
	local vitalityByDefAny = mockSheet.summonHpCurrentByDefId
	local genConfigs
	if #rosterSummonDefIds > 0 then
		genConfigs = GeneratorBuild.build({
			activeSummonId = rosterSummonDefIds[1],
			characterPoolCardIds = characterPool,
		})
	else
		genConfigs = GeneratorBuild.buildCharacterOnly(characterPool)
	end

	local generators: { GeneratorRuntime } = {}
	for _, sc in genConfigs do
		table.insert(generators, {
			generatorId = sc.generatorId,
			label = sc.label,
			cycleDuration = sc.cycleDuration,
			poolDefIds = sc.poolDefIds,
			progress01 = 0,
			armed = false,
			ownerSummonEntityId = nil,
			ownerSwitchSeq = nil,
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
	local sheetPreferredActive = mockSheet.activeSummonId
	local preferredActiveDefId: string?
	if type(sheetPreferredActive) == "string" and sheetPreferredActive ~= "" then
		preferredActiveDefId = sheetPreferredActive
	elseif #rosterSummonDefIds > 0 then
		preferredActiveDefId = rosterSummonDefIds[1]
	else
		preferredActiveDefId = nil
	end
	for _, summonDefId in rosterSummonDefIds do
		local sdef = SummonDefs.get(summonDefId)
		if sdef then
			local hpM = (sdef :: any).combatHpMax
			local hpMax = if type(hpM) == "number" then math.max(1, math.floor(hpM)) else 100
			local hpCurrent = hpMax
			if type(vitalityByDefAny) == "table" then
				local seededHp = vitalityByDefAny[sdef.id]
				if type(seededHp) == "number" then
					hpCurrent = math.clamp(math.floor(seededHp), 0, hpMax)
				end
			end
			local inn = (sdef :: any).innateAbilityId
			local innateAbilityId = if type(inn) == "string" and inn ~= "" then inn else nil
			local sumId = ("sum_%s"):format(HttpService:GenerateGUID(false))
			local row: Types.SummonSnapshot = {
				summonEntityId = sumId,
				ownerUserId = player.UserId,
				summonDefId = sdef.id,
				label = sdef.label,
				hpCurrent = hpCurrent,
				hpMax = hpMax,
				innateAbilityId = innateAbilityId,
			}
			table.insert(summons, row)
			summonById[sumId] = row
			if
				not activeSummonEntityId
				and preferredActiveDefId
				and sdef.id == preferredActiveDefId
				and hpCurrent > 0
			then
				activeSummonEntityId = sumId
			end
		end
	end
	if not activeSummonEntityId and #summons > 0 then
		for _, r in summons do
			if r.hpCurrent > 0 then
				activeSummonEntityId = r.summonEntityId
				break
			end
		end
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
		switchSeq = 0,
		switchEnergyCost = DEFAULT_SWITCH_ENERGY_COST,
		devBypassOwnership = mockSheet.devBypassOwnership,
		ownedCardIdSet = ownedSet,
		spellCooldownUntil = {},
		playerHpCurrent = playerHpCurrent,
		playerHpMax = playerHpMax,
		playerDefeated = false,
		--- `"none"` | `"quiet"` (hide / clear companion driver — **immediate** next-tick orb sync).
		_deferOrbSync = "none",
		--- Auto-promote: gameplay switch is immediate; **orb identity** stays on the KO'd row until hold ends (heartbeat + delayed sync share this).
		_deathPromoteOrbPresentationAtServerTime = nil,
		_companionOrbHoldPresentSummonEntityId = nil,
		monsterAtk = monsterAtk,
		monsterAttackAnimationSec = attackAnimSec,
		monsterCritChance = monsterCritChance,
		monsterCritMultiplier = monsterCritMultiplier,
		enemyPendingAttackByTargetId = {},
		rewardClaimedByTargetId = {},
		onEnemyDefeated = if opts then opts.onEnemyDefeated else nil,
	}, BattleSession)
	rebuildBenchEntityIds(self)
	refreshPetGeneratorFromActiveSummon(self)

	self:_fillOpeningHand()
	self.seq += 1
	self:_scheduleEnergyRegenIfNeeded()
	syncPlayerDefeatedFromHp(self)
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

local function getActiveSummonHpPair(self: BattleSession): (number, number)
	local activeId = self.activeSummonEntityId
	if activeId then
		local row = self.summonById[activeId]
		if row then
			return math.max(0, row.hpCurrent), math.max(1, row.hpMax)
		end
	end
	return 0, 1
end

local function activeSummonAliveForHud(self: BattleSession): boolean
	local activeId = self.activeSummonEntityId
	if not activeId then
		return false
	end
	local row = self.summonById[activeId]
	return row ~= nil and row.hpCurrent > 0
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
			Log:warn("openingHandNoDrawableDefs", "Opening hand aborted: no drawable card defs")
			break
		end
		local defId = CardManager.pickRandomDefId(sourcePool)
		if not defId then
			Log:warn("openingHandPickNil", "Opening hand aborted: random def pick returned nil")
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
			Log:warn("openingHandCreateNil", "createInstanceFromDef returned nil during opening hand", {
				cardDefId = defId,
				sessionId = self.battleSessionId,
			})
			continue
		end
		if not self.hand:tryAddOne(card) then
			if RunService:IsStudio() then
				Log:debug("openingHandTryAddFailed", "Opening hand add failed (hand may be full)", {
					sessionId = self.battleSessionId,
				})
			end
			break
		end
	end
	if attempts >= maxAttempts and #self.hand.cards < toDeal then
		Log:warn("openingHandMaxAttempts", "Opening hand hit max attempts before filling requested cards", {
			maxAttempts = maxAttempts,
			got = #self.hand.cards,
			want = toDeal,
			sessionId = self.battleSessionId,
		})
	end
	local got = #self.hand.cards
	if toDeal > 0 and got < toDeal then
		Log:warn("openingHandShort", "Opening hand ended with fewer cards than requested", {
			want = toDeal,
			got = got,
			handMax = self.hand.handMax,
			charPoolSize = #charPool,
			petPoolSize = #petPool,
			rawUnionSize = #rawUnion,
			nilCreates = nilCreates,
			attempts = attempts,
			sessionId = self.battleSessionId,
		})
	elseif RunService:IsStudio() and toDeal > 0 then
		local taggedPet, taggedChar = 0, 0
		for _, c in self.hand.cards do
			if c.sourceGeneratorId == PET_GENERATOR_ID then
				taggedPet += 1
			else
				taggedChar += 1
			end
		end
		Log:debug("openingHandOk", "Opening hand generated successfully", {
			want = toDeal,
			got = got,
			branchChar = fromChar,
			branchPet = fromPet,
			taggedChar = taggedChar,
			taggedPet = taggedPet,
			charPoolSize = #charPool,
			petPoolSize = #petPool,
			sessionId = self.battleSessionId,
		})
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
	local orbHpCurrent, orbHpMax = getActiveSummonHpPair(self)

	return {
		battleSessionId = self.battleSessionId,
		ownerKind = self.ownerKind,
		ownerId = self.ownerId,
		seq = self.seq,
		handMax = self.hand.handMax,
		cards = cloneCards(self.hand.cards),
		energyCurrent = self.currentEnergy,
		energyMax = self.maxEnergy,
		nextEnergyServerTime = if self.currentEnergy >= self.maxEnergy then 0 else self.nextEnergyServerTime,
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
		--- Companion HP orb only while the **active** summon row exists and is alive; otherwise mirror **player** HP.
		playerHpCurrent = if activeSummonAliveForHud(self) then orbHpCurrent else self.playerHpCurrent,
		playerHpMax = if activeSummonAliveForHud(self) then orbHpMax else self.playerHpMax,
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
			switchCooldownBypassPending = SummonSwitchCooldown.peekDeathPromoteManualBypassPending(self.player),
			switchSeq = self.switchSeq,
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
	if g.generatorId == PET_GENERATOR_ID then
		local activeOwner = self.activeSummonEntityId
		if g.ownerSummonEntityId ~= activeOwner or g.ownerSwitchSeq ~= self.switchSeq then
			local staleOwner = g.ownerSummonEntityId
			local staleSeq = g.ownerSwitchSeq
			-- Stale armed context (old summon or pre-switch token): drop safely.
			g.armed = false
			g.progress01 = 0
			g.ownerSummonEntityId = activeOwner
			g.ownerSwitchSeq = self.switchSeq
			Log:warnSensitive("petGeneratorStaleArmedDrop", "Dropped stale armed pet generator delivery after switch handoff", {
				sessionId = self.battleSessionId,
				activeSummonEntityId = activeOwner,
				contextOwnerSummonEntityId = staleOwner,
				contextOwnerSwitchSeq = staleSeq,
				activeSwitchSeq = self.switchSeq,
			})
			return false
		end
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
	if g.generatorId == PET_GENERATOR_ID then
		if not self.activeSummonEntityId then
			return
		end
		g.ownerSummonEntityId = self.activeSummonEntityId
		g.ownerSwitchSeq = self.switchSeq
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
	syncPlayerDefeatedFromHp(self)
	if self.playerDefeated then
		return
	end
	self:recoverActiveSummonIfDeadAfterDamage()
	local now = Workspace:GetServerTimeNow()
	local hasSummons = battleHasSummonCombatants(self)
	local hasAliveBench = hasAliveSummon(self)
	local attacked = false
	for _, enemy in self.enemies do
		if enemy.hpCurrent <= 0 then
			self.enemyPendingAttackByTargetId[enemy.battleTargetId] = nil
			continue
		end
		local targetId = enemy.battleTargetId
		local pending = self.enemyPendingAttackByTargetId[targetId]
		if pending then
			if now < pending.releaseAt then
				continue
			end
			local isCrit = self.monsterCritChance > 0 and math.random() < self.monsterCritChance
			local hit = if isCrit then math.floor(self.monsterAtk * self.monsterCritMultiplier + 0.5) else self.monsterAtk

			local resolvedTargetKind: "summon" | "player" | "miss" = "miss"
			local resolvedSummonEntityId: string? = nil
			local redirectReason = REDIRECT_LOCK_VALID

			if pending.lockedTargetKind == "summon" and pending.lockedSummonEntityId then
				local lockedSummon = self.summonById[pending.lockedSummonEntityId]
				if lockedSummon and lockedSummon.hpCurrent > 0 then
					resolvedTargetKind = "summon"
					resolvedSummonEntityId = pending.lockedSummonEntityId
				else
					local activeId = self.activeSummonEntityId
					local activeSummon = if activeId then self.summonById[activeId] else nil
					if activeSummon and activeSummon.hpCurrent > 0 then
						resolvedTargetKind = "summon"
						resolvedSummonEntityId = activeSummon.summonEntityId
						redirectReason = REDIRECT_LOCKED_INVALID_TO_ACTIVE
					elseif not hasSummons or not hasAliveBench then
						resolvedTargetKind = "player"
						redirectReason = REDIRECT_LOCKED_INVALID_TO_PLAYER
					else
						redirectReason = REDIRECT_LOCKED_INVALID_MISS
					end
				end
			elseif pending.lockedTargetKind == "player" then
				local activeId = self.activeSummonEntityId
				local activeSummon = if activeId then self.summonById[activeId] else nil
				if hasSummons and activeSummon and activeSummon.hpCurrent > 0 then
					resolvedTargetKind = "summon"
					resolvedSummonEntityId = activeSummon.summonEntityId
					redirectReason = REDIRECT_PLAYER_INVALID_TO_ACTIVE
				else
					resolvedTargetKind = "player"
					redirectReason = REDIRECT_PLAYER_INVALID_MISS
				end
			else
				local activeId = self.activeSummonEntityId
				local activeSummon = if activeId then self.summonById[activeId] else nil
				if hasSummons and activeSummon and activeSummon.hpCurrent > 0 then
					resolvedTargetKind = "summon"
					resolvedSummonEntityId = activeSummon.summonEntityId
					redirectReason = REDIRECT_MISS_TO_ACTIVE
				elseif not hasSummons or not hasAliveBench then
					resolvedTargetKind = "player"
					redirectReason = REDIRECT_MISS_TO_PLAYER
				else
					redirectReason = REDIRECT_MISS_STAYS_MISS
				end
			end

			local dealt = 0
			if resolvedTargetKind == "player" then
				local before = self.playerHpCurrent
				self.playerHpCurrent = math.max(0, self.playerHpCurrent - hit)
				dealt = before - self.playerHpCurrent
				fireBattleDamageViz(self.battleSessionId, "player", dealt, {
					isCritical = isCrit,
					recipientUserId = self.player.UserId,
				})
			elseif resolvedTargetKind == "summon" and resolvedSummonEntityId then
				local row = self.summonById[resolvedSummonEntityId]
				if row and row.hpCurrent > 0 then
					local before = row.hpCurrent
					row.hpCurrent = math.max(0, row.hpCurrent - hit)
					dealt = before - row.hpCurrent
					fireBattleDamageViz(self.battleSessionId, resolvedSummonEntityId, dealt, { isCritical = isCrit })
				end
			end

			self.enemyPendingAttackByTargetId[targetId] = nil
			-- Cooldown starts only after charge/release completes.
			enemy.nextActionServerTime = now + enemy.actionCooldownSec
			Log:debug("enemyCastResolve", "Enemy cast resolved with lock/redirect policy", {
				sessionId = self.battleSessionId,
				battleTargetId = targetId,
				lockedTargetKind = pending.lockedTargetKind,
				lockedSummonEntityId = pending.lockedSummonEntityId,
				resolvedTargetKind = resolvedTargetKind,
				resolvedSummonEntityId = resolvedSummonEntityId,
				redirectReason = redirectReason,
				damage = dealt,
			})
			attacked = attacked or dealt > 0
			syncPlayerDefeatedFromHp(self)
			if self.playerDefeated then
				break
			end
		elseif now >= enemy.nextActionServerTime then
			-- Cooldown filled: begin attack charge/release phase with target lock at cast start.
			local lockKind: "summon" | "player" | "miss" = "miss"
			local lockSummonEntityId: string? = nil
			local activeId = self.activeSummonEntityId
			local activeSummon = if activeId then self.summonById[activeId] else nil
			if not hasSummons or not hasAliveBench then
				lockKind = "player"
			elseif activeSummon and activeSummon.hpCurrent > 0 then
				lockKind = "summon"
				lockSummonEntityId = activeSummon.summonEntityId
			else
				lockKind = "player"
			end
			self.enemyPendingAttackByTargetId[targetId] = {
				releaseAt = now + self.monsterAttackAnimationSec,
				lockedTargetKind = lockKind,
				lockedSummonEntityId = lockSummonEntityId,
				lockedAtServerTime = now,
			}
		end
	end
	if attacked then
		self.seq += 1
	end
	syncPlayerDefeatedFromHp(self)
	self:recoverActiveSummonIfDeadAfterDamage()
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

local function applySummonBattleSwitch(
	self: any,
	targetSummonEntityId: string,
	chargeEnergy: boolean,
	suppressSwitchHandRedraw: boolean
): PlayResult
	if type(targetSummonEntityId) ~= "string" or targetSummonEntityId == "" then
		return { ok = false, reason = "bad_switch_payload" }
	end
	if self.playerDefeated then
		return { ok = false, reason = "player_defeated" }
	end
	if not battleHasSummonCombatants(self) then
		return { ok = false, reason = "no_summon_roster" }
	end
	if not hasAliveSummon(self) then
		return { ok = false, reason = "no_eligible_summon" }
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
	if chargeEnergy and self.currentEnergy < self.switchEnergyCost then
		return { ok = false, reason = "not_enough_energy_for_switch" }
	end

	--- Any intentional switch clears deferred death-promote orb presentation/hold.
	SummonSwitchingProfile.clearDeathPromoteOrbHold(self :: any)

	local oldActiveEntityId = self.activeSummonEntityId
	if chargeEnergy then
		self.currentEnergy -= self.switchEnergyCost
	end
	self.switchSeq += 1
	self.activeSummonEntityId = targetSummonEntityId
	rebuildBenchEntityIds(self)
	refreshPetGeneratorFromActiveSummon(self)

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

	if removedCount > 0 and not suppressSwitchHandRedraw then
		local activeDefId = currentActiveSummonDefId(self)
		local activeDef = nil
		if activeDefId then
			activeDef = SummonDefs.get(activeDefId)
		end
		local rawPool = nil
		if activeDef and type((activeDef :: any).poolCardIds) == "table" then
			rawPool = (activeDef :: any).poolCardIds
		end
		local activePool = nil
		if rawPool and #rawPool > 0 then
			activePool = filterDefIdsToCatalog(self.catalog, rawPool, ("switch redraw %s"):format(activeDefId or "?"))
		end
		if rawPool and #rawPool > 0 and (not activePool or #activePool == 0) then
			Log:warn("switchRedrawPoolInvalid", "Switch redraw pool had no valid catalog defs", {
				summonDefId = activeDefId or "?",
				sessionId = self.battleSessionId,
			})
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
	Log:debugSensitive("summonSwitchGeneratorContextSwap", "Applied summon switch generator context handoff", {
		sessionId = self.battleSessionId,
		fromSummonId = oldActiveEntityId,
		toSummonId = self.activeSummonEntityId,
		switchSeq = self.switchSeq,
	})
	self.seq += 1
	return { ok = true }
end

--- **`suppressSwitchHandRedraw`**: KO auto-promote removes the dead summon owner's cards **without** pool redraw (manual switches still redraw).
function BattleSession:trySwitchSummon(
	targetSummonEntityId: string,
	freeEnergy: boolean | nil,
	suppressSwitchHandRedraw: boolean | nil
): PlayResult
	return applySummonBattleSwitch(self :: any, targetSummonEntityId, freeEnergy ~= true, suppressSwitchHandRedraw == true)
end

--- Exposed for **`SummonDeathService`** (all summons KO — clear active + generators + quiet orb cue).
function BattleSession:collapseSummonRosterExhausted()
	collapseHandAndGeneratorsAfterAllSummonsDown(self :: any)
end

function BattleSession:refreshBenchEntityIds()
	rebuildBenchEntityIds(self :: any)
end

--[[
	When the active summon hits 0 HP, promote the next alive roster member without switch energy.
	Cooldown from `SummonSwitchCooldown` applies only via `BattleSwitchSummon` (F); auto-promote does not start it.
]]
function BattleSession:recoverActiveSummonIfDeadAfterDamage()
	BattleStateManager.applySummonDeathRecoveryAfterDamage(self :: any)
end

function BattleSession:consumeDeferredOrbSync(): string
	local h = self._deferOrbSync
	self._deferOrbSync = "none"
	if h == "quiet" then
		return "quiet"
	end
	return "none"
end

--- When **`Workspace:GetServerTimeNow()` ≥ scheduled time**, returns **true once** so **`SummonWorldVisuals`** applies the promoted companion (death handoff cue).
function BattleSession:consumeDeathPromoteOrbPresentation(nowServerTime: number): boolean
	local t = self._deathPromoteOrbPresentationAtServerTime
	if typeof(t) ~= "number" then
		return false
	end
	if nowServerTime < t then
		return false
	end
	self._deathPromoteOrbPresentationAtServerTime = nil
	self._companionOrbHoldPresentSummonEntityId = nil
	return true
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
	if self.playerDefeated then
		return { ok = false, reason = "player_defeated" }
	end
	local cardDef = CardDefs.get(card.defId)
	if SkillManager.canHandleCard(cardDef) then
		local castLockReason = ParticipantState.skillOrSpellBlockedReason(self :: any)
		if castLockReason then
			return { ok = false, reason = castLockReason }
		end
	end
	local srcGen = card.sourceGeneratorId
	if srcGen == PET_GENERATOR_ID then
		if not battleHasSummonCombatants(self) or not hasAliveSummon(self) then
			return { ok = false, reason = "summon_cards_unavailable" }
		end
	end
	if self.currentEnergy < card.cost then
		return { ok = false, reason = "not_enough_energy" }
	end

	if not self.devBypassOwnership and self.ownedCardIdSet then
		if not Sift.Set.has(self.ownedCardIdSet, card.defId) then
			return { ok = false, reason = "card_not_owned" }
		end
	end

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
		fireBattleDamageViz(self.battleSessionId, target.battleTargetId, dealt)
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
	if self.playerDefeated then
		return { ok = false, reason = "player_defeated" }
	end
	local castLockReason = ParticipantState.skillOrSpellBlockedReason(self :: any)
	if castLockReason then
		return { ok = false, reason = castLockReason }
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
	fireBattleDamageViz(self.battleSessionId, target.battleTargetId, dealt)
	if target.hpCurrent <= 0 then
		self:_maybeDispatchEnemyKill(target, contributorUserId)
	end
	self.seq += 1

	return { ok = true }
end

return BattleSession
