--[[
	Build generator configs from server catalogs + battle loadout (character pool + active summon).
]]
local SummonCatalog = require(script.Parent:WaitForChild("SummonCatalog"))
local CardCatalog = require(script.Parent.Parent:WaitForChild("Cards"):WaitForChild("CardCatalog"))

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

local function filterExistingCardIds(cardIds: { string }, sourceLabel: string): { string }
	local out: { string } = {}
	for _, cardId in cardIds do
		if CardCatalog.get(cardId) ~= nil then
			table.insert(out, cardId)
		else
			warn(('[GeneratorBuild] %s references missing Card "%s" (skipped)'):format(sourceLabel, cardId))
		end
	end
	return out
end

local function resolveCharacterPool(characterPoolCardIds: { string }?): { string }
	local charPool = characterPoolCardIds
	if not charPool or #charPool == 0 then
		charPool = CardCatalog.allDefIds()
	else
		charPool = filterExistingCardIds(charPool, "Character pool")
	end
	if #charPool == 0 then
		charPool = CardCatalog.allDefIds()
	end
	return charPool
end

--- Character pool only (no summon — no pet generator / no pet card draws).
local function buildCharacterOnly(characterPoolCardIds: { string }?): { GeneratorConfig }
	local charPool = resolveCharacterPool(characterPoolCardIds)
	return {
		{
			generatorId = CHARACTER_GENERATOR_ID,
			label = "Character",
			cycleDuration = CHARACTER_CYCLE,
			poolDefIds = charPool,
		},
	}
end

local function build(loadout: LoadoutForGenerators): { GeneratorConfig }
	local summon = SummonCatalog.get(loadout.activeSummonId)
	if not summon then
		error(('[GeneratorBuild] Unknown activeSummonId "%s"'):format(loadout.activeSummonId), 0)
	end

	local charPool = resolveCharacterPool(loadout.characterPoolCardIds)

	local petPool = summon.poolCardIds
	if not petPool or #petPool == 0 then
		error(('[GeneratorBuild] Summon "%s" has empty poolCardIds'):format(summon.id), 0)
	end
	petPool = filterExistingCardIds(petPool, ('Summon "%s" poolCardIds'):format(summon.id))
	if #petPool == 0 then
		warn(('[GeneratorBuild] Summon "%s" pool became empty after filtering; fallback to all cards'):format(summon.id))
		petPool = CardCatalog.allDefIds()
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
	buildCharacterOnly = buildCharacterOnly,
}

