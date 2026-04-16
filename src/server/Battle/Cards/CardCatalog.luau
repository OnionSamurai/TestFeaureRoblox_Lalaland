--[[
	Server-facing card catalog proxy.
	Authoritative defs: Server/Data/Battle/Card/Registry + per-card modules.
]]

local CatalogIndex = require(script.Parent.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local CardDefs = CatalogIndex.CardDefs

local function get(defId: string)
	return CardDefs.get(defId)
end

local function allDefIds(): { string }
	return CardDefs.allIds()
end

return {
	DEFS = CardDefs.DEFS,
	get = get,
	allDefIds = allDefIds,
}

