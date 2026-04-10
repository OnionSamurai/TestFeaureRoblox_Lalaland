--[[
	Server-only battle catalog index. Require from server code only.
	Per-type data lives in Data/<Card|Spell|...>/Registry.luau plus one file per entry.
]]

local root = script.Parent

local CardDefs = require(root:WaitForChild("Card"):WaitForChild("Registry"))
local SpellDefs = require(root:WaitForChild("Spell"):WaitForChild("Registry"))
local MonsterDefs = require(root:WaitForChild("Monster"):WaitForChild("Registry"))
local SummonDefs = require(root:WaitForChild("Summon"):WaitForChild("Registry"))
local EquipmentDefs = require(root:WaitForChild("Equipment"):WaitForChild("Registry"))
local ModifierDefs = require(root:WaitForChild("Modifier"):WaitForChild("Registry"))
local ZoneDefs = require(root:WaitForChild("Zone"):WaitForChild("Registry"))

local function exists(kind: string, id: string): boolean
	if kind == "card" then
		return CardDefs.get(id) ~= nil
	elseif kind == "spell" then
		return SpellDefs.get(id) ~= nil
	elseif kind == "monster" then
		return MonsterDefs.get(id) ~= nil
	elseif kind == "summon" then
		return SummonDefs.get(id) ~= nil
	elseif kind == "equipment" then
		return EquipmentDefs.get(id) ~= nil
	elseif kind == "modifier" then
		return ModifierDefs.get(id) ~= nil
	elseif kind == "zone" then
		return ZoneDefs.get(id) ~= nil
	end
	return false
end

return {
	CardDefs = CardDefs,
	SpellDefs = SpellDefs,
	MonsterDefs = MonsterDefs,
	SummonDefs = SummonDefs,
	EquipmentDefs = EquipmentDefs,
	ModifierDefs = ModifierDefs,
	ZoneDefs = ZoneDefs,
	exists = exists,
}
