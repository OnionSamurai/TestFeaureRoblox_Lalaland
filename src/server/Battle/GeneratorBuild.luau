--[[
	Build generator configs from server catalogs + battle loadout (character pool + active summon).
]]
local SummonCatalog = require(script.Parent:WaitForChild("SummonCatalog"))
local CardCatalog = require(script.Parent:WaitForChild("CardCatalog"))

export type GeneratorConfig = {
	generatorId: string,
	label: string,
	cycleDuration: number,
	poolDefIds: { string },
}

export type LoadoutForGenerators = {
	activeSummonId: string,
	--- If empty/nil, caller uses all card ids from catalog (until ownership restricts).
	characterPoolCardIds: { string }?,
}

local CHARACTER_CYCLE = 2.8
local CHARACTER_GENERATOR_ID = "pool_character"
local PET_GENERATOR_ID = "pool_pet"

local function build(loadout: LoadoutForGenerators): { GeneratorConfig }
	local summon = SummonCatalog.get(loadout.activeSummonId)
	if not summon then
		error(('[GeneratorBuild] Unknown activeSummonId "%s"'):format(loadout.activeSummonId), 0)
	end

	local charPool = loadout.characterPoolCardIds
	if not charPool or #charPool == 0 then
		charPool = CardCatalog.allDefIds()
	end

	local petPool = summon.poolCardIds
	if not petPool or #petPool == 0 then
		error(('[GeneratorBuild] Summon "%s" has empty poolCardIds'):format(summon.id), 0)
	end

	return {
		{
			generatorId = CHARACTER_GENERATOR_ID,
			label = "Character",
			cycleDuration = CHARACTER_CYCLE,
			poolDefIds = charPool,
		},
		{
			generatorId = PET_GENERATOR_ID,
			label = summon.label,
			cycleDuration = summon.defaultCycleDuration,
			poolDefIds = petPool,
		},
	}
end

return {
	build = build,
}
