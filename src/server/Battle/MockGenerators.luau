--[[
	Mock **generator** configs: **character pool** + **summon pet** (core battle model).

	Opening hand is filled by BattleSessionMock. Ongoing delivery uses `deliveryTurnOrder`:
	first **armed** generator delivers, then that index moves to the back (round-robin).
]]

export type GeneratorConfig = {
	generatorId: string,
	label: string,
	cycleDuration: number,
	poolDefIds: { string },
}

local function buildDefaultGenerators(allDefIds: { string }): { GeneratorConfig }
	return {
		{
			generatorId = "pool_character",
			label = "Character",
			cycleDuration = 2.8,
			poolDefIds = allDefIds,
		},
		{
			generatorId = "pool_pet",
			label = "Summon",
			cycleDuration = 3.5,
			poolDefIds = allDefIds,
		},
	}
end

return {
	buildDefaultGenerators = buildDefaultGenerators,
}
