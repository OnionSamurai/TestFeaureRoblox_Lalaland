--[[
	One-time content integrity: broken references fail fast at server boot.
	Requires CatalogIndex (all registries loaded).
]]

local function assertTrue(cond: boolean, msg: string)
	if not cond then
		error("[ValidateCatalogs] " .. msg, 0)
	end
end

local function run(index: any)
	local Card = index.CardDefs
	local Spell = index.SpellDefs
	local Monster = index.MonsterDefs
	local Summon = index.SummonDefs
	local Equipment = index.EquipmentDefs
	local Modifier = index.ModifierDefs
	local Zone = index.ZoneDefs
	local Item = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Items"):WaitForChild("Registry"))
	local MonsterAnimationService = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("MonsterAnimationService"))

	for _, m in Monster.DEFS do
		for _, spellId in m.spellIds do
			assertTrue(Spell.get(spellId) ~= nil, string.format('Monster "%s" spellIds: missing Spell "%s"', m.id, spellId))
		end
		local sheet = MonsterAnimationService.getSpriteSheet(m :: any)
		if sheet then
			local ok, err = MonsterAnimationService.validate(sheet)
			assertTrue(ok, string.format('Monster "%s" spriteSheet: %s', m.id, err or "invalid"))
		end
		if (m :: any).lootTable then
			for _, entry in (m :: any).lootTable do
				local id = entry.itemId
				if type(id) == "string" and id ~= "" and id ~= "none" then
					assertTrue(Item.get(id) ~= nil, string.format('Monster "%s" lootTable: missing Item "%s"', m.id, id))
				end
			end
		end
	end

	for _, s in Summon.DEFS do
		for _, cardId in s.poolCardIds do
			if Card.get(cardId) == nil then
				warn(string.format('[ValidateCatalogs] Summon "%s" poolCardIds: missing Card "%s" (will be skipped)', s.id, cardId))
			end
		end
		if s.baseSpellIds then
			for _, spellId in s.baseSpellIds do
				assertTrue(
					Spell.get(spellId) ~= nil,
					string.format('Summon "%s" baseSpellIds: missing Spell "%s"', s.id, spellId)
				)
			end
		end
	end

	for _, e in Equipment.DEFS do
		for _, modId in e.grantsModifierIds do
			assertTrue(
				Modifier.get(modId) ~= nil,
				string.format('Equipment "%s" grantsModifierIds: missing Modifier "%s"', e.id, modId)
			)
		end
	end

	for _, z in Zone.DEFS do
		assertTrue(z.packSizeMin > 0, string.format('Zone "%s" packSizeMin must be > 0', z.id))
		assertTrue(z.packSizeMax >= z.packSizeMin, string.format('Zone "%s" packSizeMax must be >= packSizeMin', z.id))
		assertTrue(z.maxAlive >= z.packSizeMin, string.format('Zone "%s" maxAlive must be >= packSizeMin', z.id))
		assertTrue(z.engageDistance > 0, string.format('Zone "%s" engageDistance must be > 0', z.id))
		assertTrue(z.breakDistance > 0, string.format('Zone "%s" breakDistance must be > 0', z.id))
		assertTrue(
			z.breakDistance >= z.engageDistance,
			string.format('Zone "%s" breakDistance must be >= engageDistance', z.id)
		)
		for _, monsterId in z.allowedMonsterIds do
			assertTrue(
				Monster.get(monsterId) ~= nil,
				string.format('Zone "%s" allowedMonsterIds: missing Monster "%s"', z.id, monsterId)
			)
		end
		local topUp = (z :: any).spawnTopUpPerTickMax
		if topUp ~= nil then
			assertTrue(type(topUp) == "number", string.format('Zone "%s" spawnTopUpPerTickMax must be a number', z.id))
			assertTrue(topUp >= 1, string.format('Zone "%s" spawnTopUpPerTickMax must be >= 1', z.id))
			assertTrue(
				topUp <= z.maxAlive,
				string.format('Zone "%s" spawnTopUpPerTickMax must be <= maxAlive', z.id)
			)
		end
	end
end

return {
	run = run,
}
