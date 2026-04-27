--[[
	Mock card set registry. Parent folder holds mock_* card modules.
]]

export type CardDef = {
	id: string,
	cost: number,
	label: string,
	type: string?,
	--- Preferred: composable skill effect list.
	effects: { any }?,
	--- When set, cards apply this much damage to the encounter (after shield).
	damage: number?,
	--- When set (>0), card is treated as a heal skill.
	healAmount: number?,
	--- Client VFX routing metadata used by SkillManager.
	targetType: string?,
	targetMode: string?,
	vfxSetId: string?,
	vfxSourcePath: string?,
}

local parent = script.Parent

local function isValidCardDef(def: any): boolean
	return type(def) == "table"
		and type(def.id) == "string"
		and def.id ~= ""
		and type(def.label) == "string"
		and def.label ~= ""
		and type(def.cost) == "number"
end

local function loadCardDefs(): { CardDef }
	local moduleScripts: { ModuleScript } = {}
	for _, child in parent:GetChildren() do
		if child:IsA("ModuleScript") and child ~= script and string.match(child.Name, "^mock_") then
			table.insert(moduleScripts, child)
		end
	end

	table.sort(moduleScripts, function(a, b)
		return a.Name < b.Name
	end)

	local out: { CardDef } = {}
	for _, moduleScript in moduleScripts do
		local ok, result = pcall(require, moduleScript)
		if not ok then
			warn(("[Card.Mock.Registry] Failed to require %s: %s"):format(moduleScript.Name, tostring(result)))
			continue
		end
		if not isValidCardDef(result) then
			warn(("[Card.Mock.Registry] Invalid card def in %s"):format(moduleScript.Name))
			continue
		end
		table.insert(out, result :: CardDef)
	end
	return out
end

local defs: { CardDef } = loadCardDefs()
local byId: { [string]: CardDef } = {}
for _, def in defs do
	if byId[def.id] then
		warn(("[Card.Mock.Registry] Duplicate card id '%s' (keeping latest)"):format(def.id))
	end
	byId[def.id] = def
end

local function get(cardId: string): CardDef?
	return byId[cardId]
end

local function allIds(): { string }
	local ids = table.create(#defs)
	for i, def in defs do
		ids[i] = def.id
	end
	return ids
end

return {
	DEFS = defs,
	get = get,
	allIds = allIds,
}
