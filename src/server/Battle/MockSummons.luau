--[[
	Two mock generators: **character pool** + **summon pet** (design direction).

	Opening hand is filled by the session (see BattleSessionMock). Ongoing delivery uses
	`deliveryTurnOrder`: first **armed** generator delivers, then that index moves to the back.
]]

export type SummonConfig = {
	summonId: string,
	label: string,
	cycleDuration: number,
	poolDefIds: { string },
}

local function buildDefaultPools(allDefIds: { string }): { SummonConfig }
	return {
		{
			summonId = "pool_character",
			label = "Character",
			cycleDuration = 2.8,
			poolDefIds = allDefIds,
		},
		{
			summonId = "pool_pet",
			label = "Summon",
			cycleDuration = 3.5,
			poolDefIds = allDefIds,
		},
	}
end

return {
	buildDefaultPools = buildDefaultPools,
}
