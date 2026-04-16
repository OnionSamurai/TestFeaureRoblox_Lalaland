--!strict
--[[
	Authoritative battle state mutation helpers used by SkillSystem effects.
]]

local StateManager = {}

function StateManager.getMissingPlayerHp(session: any): number
	local maxHp = math.max(1, session.playerHpMax or 1)
	local currentHp = math.clamp(session.playerHpCurrent or maxHp, 0, maxHp)
	return math.max(0, maxHp - currentHp)
end

function StateManager.applyHealToPlayer(session: any, amount: number): number
	local maxHp = math.max(1, session.playerHpMax or 1)
	local currentHp = math.clamp(session.playerHpCurrent or maxHp, 0, maxHp)
	local add = math.max(0, math.floor(amount + 0.5))
	local nextHp = math.clamp(currentHp + add, 0, maxHp)
	session.playerHpCurrent = nextHp
	return nextHp - currentHp
end

function StateManager.clearPlayerDebuffs(session: any, dispelTags: { string }?): number
	local statusRows = session.playerDebuffs
	if type(statusRows) ~= "table" or #statusRows == 0 then
		return 0
	end

	local allow: { [string]: boolean } = {}
	if dispelTags and #dispelTags > 0 then
		for _, tag in dispelTags do
			if type(tag) == "string" and tag ~= "" then
				allow[string.lower(tag)] = true
			end
		end
	end

	local out = table.create(#statusRows)
	local removed = 0
	for _, row in statusRows do
		local tag = if type(row) == "table" and type(row.tag) == "string" then string.lower(row.tag) else nil
		local shouldRemove = (next(allow) == nil) or (tag ~= nil and allow[tag] == true)
		if shouldRemove then
			removed += 1
		else
			table.insert(out, row)
		end
	end
	session.playerDebuffs = out
	return removed
end

return StateManager

