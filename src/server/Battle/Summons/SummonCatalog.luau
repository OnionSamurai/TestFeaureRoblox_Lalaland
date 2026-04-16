--[[
	Server-facing summon catalog proxy.
	Authoritative defs: Server/Data/Battle/Summon/Registry + per-summon modules.
]]

local CatalogIndex = require(script.Parent.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local function get(defId: string)
	return SummonDefs.get(defId)
end

local function allDefIds(): { string }
	return SummonDefs.allIds()
end

return {
	DEFS = SummonDefs.DEFS,
	get = get,
	allDefIds = allDefIds,
}

