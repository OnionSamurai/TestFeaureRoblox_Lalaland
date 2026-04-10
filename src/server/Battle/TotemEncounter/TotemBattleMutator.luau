--[[
	Battle session hooks applied across all totem records (target id → runtime mutation).
]]

local PatrolRandom = require(script.Parent.Parent:WaitForChild("Behaviors"):WaitForChild("PatrolRandom"))
local TotemLogic = require(script.Parent:WaitForChild("TotemLogic"))
local TotemRegistry = require(script.Parent:WaitForChild("TotemRegistry"))

local TotemBattleMutator = {}

local function forEachMatchingRuntime(targetSet: { [string]: boolean }, fn: (any) -> ())
	for _, rec in TotemRegistry.getAllRecords() do
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if targetSet[rt.battleTargetId] then
					fn(rt)
				end
			end
		end
	end
end

function TotemBattleMutator.markTargetsInSession(targetIds: { string }, sessionId: string)
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	forEachMatchingRuntime(set, function(rt: any)
		rt.inSession = true
		rt.escapeAt = nil
		rt.host:SetAttribute("BattleSessionId", sessionId)
		PatrolRandom.cancelPatrolTween(rt)
		rt:syncWorldAppearance()
	end)
end

function TotemBattleMutator.clearTargetsSession(targetIds: { string }, sessionId: string)
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	forEachMatchingRuntime(set, function(rt: any)
		local attr = rt.host:GetAttribute("BattleSessionId")
		if attr == sessionId then
			rt.inSession = false
			rt.host:SetAttribute("BattleSessionId", nil)
			PatrolRandom.resumeAfterWorldSession(rt)
			rt:syncWorldAppearance()
		elseif rt.inSession and (typeof(attr) ~= "string" or attr == "") then
			-- Stale flag: session id was cleared before we ran (e.g. old ordering); still need patrol + re-engage.
			rt.inSession = false
			rt.host:SetAttribute("BattleSessionId", nil)
			PatrolRandom.resumeAfterWorldSession(rt)
			rt:syncWorldAppearance()
		end
	end)
end

function TotemBattleMutator.markTargetsPendingEscape(targetIds: { string }, delaySec: number, sessionId: string?)
	local now = os.clock()
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	forEachMatchingRuntime(set, function(rt: any)
		if sessionId == nil or rt.host:GetAttribute("BattleSessionId") == sessionId then
			rt.inSession = false
			rt.escapeAt = now + math.max(0, delaySec)
			rt.host:SetAttribute("BattleSessionId", nil)
			PatrolRandom.resumeAfterWorldSession(rt)
			rt:syncWorldAppearance()
		end
	end)
end

function TotemBattleMutator.destroyTargets(targetIds: { string }, sessionId: string?)
	local set: { [string]: boolean } = {}
	for _, id in targetIds do
		set[id] = true
	end
	for _, rec in TotemRegistry.getAllRecords() do
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if set[rt.battleTargetId] then
					if sessionId == nil or rt.host:GetAttribute("BattleSessionId") == sessionId then
						rt.inSession = false
						rt.host:SetAttribute("BattleSessionId", nil)
						if rt.host.Parent then
							rt.host:Destroy()
						end
					end
				end
			end
		end
		TotemLogic.pruneDestroyedRuntimes(rec)
	end
end

function TotemBattleMutator.getZoneIdByTargetId(targetId: string): string?
	for _, rec in TotemRegistry.getAllRecords() do
		for _, pack in rec.packs do
			for _, rt in pack.monsterRuntimes do
				if rt.battleTargetId == targetId then
					return rec.zoneDef.zoneId
				end
			end
		end
	end
	return nil
end

return TotemBattleMutator
