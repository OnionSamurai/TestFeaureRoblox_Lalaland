return {
	id = "monster_forest_wolf",
	label = "Forest Wolf",
	baseHp = 20,
	baseAtk = 40,
	actionCooldownSec = 4.2,
	attackAnimationSec = 1.35,
	critChance = 0.12,
	critMultiplier = 1.6,
	spellIds = { "spell_claw_strike" },
	tags = { "beast", "coldWeak" },
	killRewardGold = 18,
	killRewardExp = 12,
	--- Replace imageAssetId with your rbx texture; frame indices are 1-based row-major on the grid.
	spriteSheet = {
		imageAssetId = "rbxassetid://90005997789292",
		textureWidthPx = 1024,
		textureHeightPx = 1024,
		gridColumns = 4,
		gridRows = 4,
		ranges = {
			{ name = "idle", from = 1, to = 4 },
			{ name = "hurt", from = 5, to = 6 },
		},
	},
	lootPickCount = 4,
	lootTable = {
		{ itemId = "none", weight = 25 },
		{ itemId = "mat_wolf_fang", weight = 35 },
		{ itemId = "mat_rough_hide", weight = 15 },
		{ itemId = "util_monster_skill_speed", weight = 5 },
	},
}
