return {
	id = "buff_monster_shield_50",
	scope = "enemyMonster",
	stat = "shield",
	op = "add",
	value = 50,
	--- Absorbs incoming damage before HP; `stat` is excluded from HP evaluation.
	kind = "shield",
}
