return {
	id = "monster_forest_wolf",
	label = "Forest Wolf",
	baseHp = 20,
	baseAtk = 56,
	actionCooldownSec = 4.2,
	spellIds = { "spell_claw_strike" },
	tags = { "beast", "coldWeak" },
	killRewardGold = 18,
	killRewardExp = 12,
	lootPickCount = 4,
	lootTable = {
		{ itemId = "none", weight = 25 },
		{ itemId = "mat_wolf_fang", weight = 35 },
		{ itemId = "mat_rough_hide", weight = 15 },
		{ itemId = "util_monster_skill_speed", weight = 5 },
	},
}
