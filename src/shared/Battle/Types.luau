--[[
	Plain data shapes for battle hand / energy / per-generator wheels (`generatorId`). No game services.
]]

export type CardDefId = string

export type CardInstance = {
	instanceId: string,
	defId: CardDefId,
	label: string,
	cost: number,
	targetMode: string?,
	sourceGeneratorId: string?,
	summonOwnerEntityId: string?,
}

export type HandSnapshot = {
	cards: { CardInstance },
	handMax: number,
	seq: number,
}

--- One row in BattleStatePayload.wheels (character pool, summon pet, etc.).
export type GeneratorWheelSnapshot = {
	generatorId: string,
	label: string,
	progress01: number,
	ready: boolean,
}

--- Client HUD: primary encounter target (stable id + HP after server modifiers).
export type MonsterPreview = {
	battleTargetId: string,
	displayName: string,
	monsterId: string,
	hpCurrent: number,
	hpMax: number,
	--- Encounter shield (0 when none); absorbs damage before HP.
	shieldCurrent: number,
	shieldMax: number,
	--- Monster auto-attack cadence (server time); UI shows cooldown wheel.
	actionCooldownSec: number,
	--- When the monster will next deal damage to the player (Workspace:GetServerTimeNow).
	nextActionServerTime: number,
}

export type EnemySnapshot = {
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

--- Authoritative party summon (combat HP; visuals driven client-side from snapshot).
export type SummonSnapshot = {
	summonEntityId: string,
	ownerUserId: number,
	summonDefId: string,
	label: string,
	hpCurrent: number,
	hpMax: number,
	innateAbilityId: string?,
}

export type SummonRosterSnapshot = {
	--- Def ids selected for this battle session (slot order).
	rosterSummonDefIds: { string },
	--- Active runtime summon entity id, when one exists.
	activeSummonEntityId: string?,
	--- Bench runtime summon entity ids.
	benchSummonEntityIds: { string }?,
	--- Remaining switch cooldown in seconds (0 when ready).
	switchCooldownRemaining: number?,
	--- Current switch energy cost baseline.
	switchEnergyCost: number?,
	--- One-shot: next manual F-switch may ignore cooldown (after death auto-promote under global CD).
	switchCooldownBypassPending: boolean?,
	--- Monotonic per-session counter for equip switches (**`BattleSession.switchSeq`**). Client uses for post-switch redraw timing.
	switchSeq: number?,
}

--- Post-reward multipliers (bounded; not raw modifier tables).
export type RewardPreview = {
	goldGainMul: number,
	expGainMul: number,
}

export type SpellCooldownRow = {
	spellId: string,
	--- When spell becomes ready; server time from Workspace:GetServerTimeNow().
	cooldownEndsAtServerTime: number,
}

export type BattleEngageStatePayload = {
	engageReady: boolean,
	zoneId: string?,
	nearestBattleTargetId: string?,
	nearestMonsterId: string?,
	candidateTargetIds: { string }?,
	candidateCount: number?,
}

--- Replicated battle HUD + hand (full snapshot v1).
export type BattleStatePayload = {
	battleSessionId: string,
	ownerKind: "player" | "party",
	ownerId: string,
	seq: number,
	handMax: number,
	cards: { CardInstance },
	energyCurrent: number,
	energyMax: number,
	--- Absolute server time when the next +1 energy arrives; 0 if energy is full.
	nextEnergyServerTime: number,
	regenPeriod: number,
	wheels: { GeneratorWheelSnapshot },
	--- When present and increments, client may bump draw-wave epoch for stagger.
	drawWave: number?,
	enemies: { EnemySnapshot }?,
	monsterPreview: MonsterPreview?,
	--- Player battle HP orb: **summon fights** mirror active summon HP; **no-summon fights** use profile player HP.
	playerHpCurrent: number,
	playerHpMax: number,
	allyUserIds: { number }?,
	--- Active summons for this battle (party members when wired; solo = owner's active summon).
	summons: { SummonSnapshot }?,
	--- Roster + active/bench contract for summon switching foundations.
	summonRoster: SummonRosterSnapshot?,
	rewardPreview: RewardPreview?,
	spellCooldowns: { SpellCooldownRow }?,
}

export type BattlePlayTargetPayload = {
	selectionKind: "enemy" | "ally" | "self" | "free",
	enemyTargetId: string?,
	allyUserId: number?,
	--- When set with selectionKind ally, targets a friendly summon (teammate or self).
	summonEntityId: string?,
	freeOrigin: Vector3?,
	freeDirection: Vector3?,
	freeRange: number?,
}

return {}
