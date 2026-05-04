return {
	id = "zone_forest_1",
	label = "Forest Edge",
	zoneId = "forest-zone",
	allowedMonsterIds = {
		"monster_forest_wolf",
	},
	packSizeMin = 1,
	packSizeMax = 4,
	activationDistance = 130,
	-- Player HRP must be within this distance of **any** pack member to engage; whole pack then joins.
	engageDistance = 42,
	breakDistance = 90,
	patrolRadius = 18,
	respawnCooldownSec = 1,
	maxAlive = 12,
	maxReinforcementSlots = 12,
	-- Totem: engage-only spawn; totem instance destroys right after spawning pack. Optional totemFleeSuppressRadius for flee crowding anchor.
	passiveSpawnEnabled = false,
}
