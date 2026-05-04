--[[
	Player battle profile sheet (energy + hand + loadout ids).
	ProfileService can override loadout/state via BattleProfile.resolveBattleSheet.
]]

export type PlayerBattleSheet = {
	maxEnergy: number,
	startingEnergy: number,
	regenPeriod: number,
	baseHandMax: number,
	extraHandMax: number,
	rewardModifierInstances: {
		{
			instanceId: string,
			modifierId: string,
			appliedAtServerTime: number,
			durationSec: number,
			source: string?,
		}
	},
	equippedEquipmentIds: { string },
	activeSummonId: string,
	--- Summon def ids the player has unlocked (collection). UI + future gating; loadout must be subset when enforced.
	ownedSummonIds: { string }?,
	--- Run/battle summon loadout (up to 3). Slot 1 is preferred initial active when valid.
	summonLoadoutIds: { string }?,
	--- Server: persisted current HP **per summon def id** (0 = dead on belt, still equipped). Missing keys ⇒ full HP until written.
	summonHpCurrentByDefId: { [string]: number }?,
	--- Legacy: pre-vitality saves trimmed belt empty on all KO; keeps empty until UI adds summons.
	summonLoadoutExplicitlyEmpty: boolean?,
	--- If nil/empty, generator uses all card ids (subject to ownership filter).
	characterPoolCardIds: { string }?,
	--- If empty/nil and devBypassOwnership, all cards are playable; else must be in this set.
	ownedCardIds: { string }?,
	--- When true, ownership checks for playing cards are skipped (Studio / dev).
	devBypassOwnership: boolean,
	encounterMonsterId: string,
	--- Player HP pool during battle (monster attacks reduce this).
	playerBattleHpMax: number,
	--- Current player HP carried between battles (humanoid-like persistence).
	playerBattleHpCurrent: number,
}

-- Starter tuning: see Devlog/Feature/CoreLog/Battle-Starter-Tuning.md
local DEFAULT: PlayerBattleSheet = {
	maxEnergy = 10,
	startingEnergy = 3,
	regenPeriod = 2,
	baseHandMax = 4,
	extraHandMax = 0,
	rewardModifierInstances = {
		{
			instanceId = "mock_exp_boost_30m_1",
			modifierId = "boost_exp_x2",
			appliedAtServerTime = 0,
			durationSec = 30 * 60,
			source = "dev_test",
		},
	},
	equippedEquipmentIds = {
		"equip_xp_mentor_sigil",
	},
	--- Template roster when profile keys are missing; **saved `Battle` overrides** on load. For explicit empty-roster
	--- tests use **`MockProfile` scenario `zero_summons`** (`UseMockDataService`), not production defaults.
	activeSummonId = "summon_starter_fox",
	ownedSummonIds = { "summon_starter_fox", "summon_ice_sprite", "summon_stone_wisp" },
	summonLoadoutIds = { "summon_starter_fox", "summon_ice_sprite", "summon_stone_wisp" },
	characterPoolCardIds = {},
	ownedCardIds = {},
	devBypassOwnership = true,
	encounterMonsterId = "monster_forest_wolf",
	playerBattleHpMax = 100,
	playerBattleHpCurrent = 100,
}

return {
	DEFAULT = DEFAULT,
}
