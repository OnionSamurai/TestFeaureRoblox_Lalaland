--!strict
--[[
	Map `mocksummon`-tagged pickup parts → summon def ids (mocktest collectible wiring).

	Primary: attribute **`Summon`** (string **`A` / `B` / `C`** or text containing that letter;
	number **1–3** → A/B/C). Maps to defs:
	  A → summon_starter_fox, B → summon_ice_sprite, C → summon_stone_wisp

	Legacy optional booleans (**`SummonA` / `SummonB` / `SummonC`**, truthy) still work; tiers are merged
	with dedupe (primary value first).
]]

local LETTER_TO_DEF: { [string]: string } = {
	A = "summon_starter_fox",
	B = "summon_ice_sprite",
	C = "summon_stone_wisp",
}

local SUMMON_VALUE_ATTRIBUTE = "Summon"
local LEGACY_ORDERED_ATTRS = { "SummonA", "SummonB", "SummonC" }

local LEGACY_ATTR_TO_DEF: { [string]: string } = {
	SummonA = "summon_starter_fox",
	SummonB = "summon_ice_sprite",
	SummonC = "summon_stone_wisp",
}

local function trim(raw: string): string
	raw = select(1, raw:gsub("^%s+", ""))
	raw = select(1, raw:gsub("%s+$", ""))
	return raw
end

local function attrLegacyOn(value: any): boolean
	if value == nil then
		return false
	end
	if value == true or value == 1 then
		return true
	end
	if typeof(value) == "string" then
		local s = string.lower(trim(value :: string))
		if s == "" then
			return false
		end
		return s ~= "false" and s ~= "0" and s ~= "off"
	end
	if typeof(value) == "number" then
		return value ~= 0
	end
	return false
end

--- First matching A/B/C in order of characters (so `SummonA` / suffix `…A` still resolves to fox).
local function letterKeyFromSummonValue(value: string): string?
	local upper = string.upper(trim(value))
	if upper == "" then
		return nil
	end
	for i = 1, #upper do
		local ch = string.sub(upper, i, i)
		if LETTER_TO_DEF[ch] ~= nil then
			return ch
		end
	end
	return nil
end

local function defIdFromSummonAttribute(value: any): string?
	if typeof(value) == "number" then
		local n = math.floor(value)
		if n >= 1 and n <= 3 then
			local ch = string.sub("ABC", n, n)
			return LETTER_TO_DEF[ch]
		end
	end
	if typeof(value) == "string" then
		local key = letterKeyFromSummonValue(value :: string)
		if key then
			return LETTER_TO_DEF[key]
		end
	end
	return nil
end

local MockSummonPartKeys = {}

--- Primary attribute name for **`Summon` = `A|B|C`** (mock designer convention).
MockSummonPartKeys.SUMMON_VALUE_ATTRIBUTE = SUMMON_VALUE_ATTRIBUTE

--- Legacy boolean attribute names (**SummonA**, etc.), still read after `Summon`.
MockSummonPartKeys.ORDERED_ATTRIBUTE_NAMES = LEGACY_ORDERED_ATTRS

--- Returns defs: **`Summon`** value first (if any), then legacy tiers **A → B → C**, deduped.
function MockSummonPartKeys.grantedDefIdsFromInstance(inst: Instance): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}

	local fromPrimary = defIdFromSummonAttribute(inst:GetAttribute(SUMMON_VALUE_ATTRIBUTE))
	if fromPrimary and not seen[fromPrimary] then
		seen[fromPrimary] = true
		table.insert(out, fromPrimary)
	end

	for _, attrName in LEGACY_ORDERED_ATTRS do
		if attrLegacyOn(inst:GetAttribute(attrName)) then
			local defId = LEGACY_ATTR_TO_DEF[attrName]
			if defId and not seen[defId] then
				seen[defId] = true
				table.insert(out, defId)
			end
		end
	end
	return out
end

return MockSummonPartKeys
