--[[
	Mock player battle sheet (energy + hand cap).
]]

export type MockSheet = {
	maxEnergy: number,
	--- Energy at battle enter (`currentEnergy`); regen fills toward `maxEnergy`.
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
}

-- Starter tuning: see Devlog/Feature/CoreLog/Battle-Starter-Tuning.md
local DEFAULT: MockSheet = {
	maxEnergy = 10,
	startingEnergy = 3,
	regenPeriod = 2,
	baseHandMax = 4,
	extraHandMax = 0,
	-- Example 30-min progression boost for mock testing.
	rewardModifierInstances = {
		{
			instanceId = "mock_exp_boost_30m_1",
			modifierId = "boost_exp_x2",
			appliedAtServerTime = 0,
			durationSec = 30 * 60,
			source = "dev_test",
		},
	},
	-- Equipment-loadout style boosts; session maps equipment -> modifier instances.
	equippedEquipmentIds = {
		"equip_xp_mentor_sigil",
	},
}

return {
	DEFAULT = DEFAULT,
}
