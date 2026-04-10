return {
	id = "monster_glacier_hound",
	label = "Glacier Hound",
	baseHp = 180,
	baseAtk = 22,
	actionCooldownSec = 2.6,
	spellIds = { "spell_frost_bite", "spell_claw_strike" },
	tags = { "beast", "cold" },
	killRewardGold = 28,
	killRewardExp = 22,
	lootPickCount = 4,
	lootTable = {
		{ itemId = "none", weight = 40 },
		{ itemId = "mat_frost_shard", weight = 30 },
		{ itemId = "util_monster_skill_power", weight = 22 },
		{ itemId = "mat_glacier_core", weight = 8 },
	},
}
