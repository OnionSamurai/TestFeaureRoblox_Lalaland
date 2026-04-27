--!strict
--[[
	Authoritative battle state mutation helpers used by SkillSystem effects.
]]

local StateManager = {}
local Players = game:GetService("Players")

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

local function applyHealToHumanoid(humanoid: Humanoid, amount: number): number
	local add = math.max(0, math.floor(amount + 0.5))
	if add <= 0 then
		return 0
	end
	local before = humanoid.Health
	humanoid.Health = math.clamp(before + add, 0, humanoid.MaxHealth)
	return math.max(0, humanoid.Health - before)
end

local function applyHealToSummon(session: any, summonEntityId: string, amount: number): number
	local byId = session.summonById
	if typeof(byId) ~= "table" then
		return 0
	end
	local sum = (byId :: any)[summonEntityId]
	if not sum or typeof(sum.hpCurrent) ~= "number" or typeof(sum.hpMax) ~= "number" then
		return 0
	end
	if sum.hpCurrent <= 0 then
		return 0
	end
	local add = math.max(0, math.floor(amount + 0.5))
	if add <= 0 then
		return 0
	end
	local before = sum.hpCurrent
	sum.hpCurrent = math.clamp(before + add, 0, math.max(1, sum.hpMax))
	return sum.hpCurrent - before
end

function StateManager.applyHealToResolvedTarget(session: any, amount: number, resolvedTarget: any): number
	local kind = if resolvedTarget and typeof(resolvedTarget.kind) == "string" then resolvedTarget.kind else "self"
	if kind == "self" then
		return StateManager.applyHealToPlayer(session, amount)
	end
	if kind == "ally" then
		local sEnt = if resolvedTarget then resolvedTarget.summonEntityId else nil
		if typeof(sEnt) == "string" and sEnt ~= "" then
			return applyHealToSummon(session, sEnt, amount)
		end
		local allyUserId = if resolvedTarget then resolvedTarget.allyUserId else nil
		if typeof(allyUserId) == "number" then
			local allyPlayer = Players:GetPlayerByUserId(math.floor(allyUserId))
			local allyCharacter = if allyPlayer then allyPlayer.Character else nil
			local allyHumanoid = if allyCharacter then allyCharacter:FindFirstChildOfClass("Humanoid") else nil
			if allyHumanoid then
				return applyHealToHumanoid(allyHumanoid, amount)
			end
		end
		return 0
	end
	return StateManager.applyHealToPlayer(session, amount)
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

