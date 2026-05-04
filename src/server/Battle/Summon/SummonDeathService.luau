--!strict
--[[
	KO-driven **death handoff**: presentation hold (**`SummonFollowerConfig.clientSummonDeathFadeSec`**), then **`SummonEquipService.trySwitchActiveEntity`**
	(free energy, **no hand redraw**) to the next alive row. Manual bench switches still destroy + redraw cards. Roster wipe calls **`BattleSession:collapseSummonRosterExhausted`** (quiet orb).

	Client **`SummonVisualSmoother`** still owns fade/sink cosmetics; timers here mirror that duration for orb replicate + switch VFX sequencing.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleFolder = script.Parent.Parent

local SummonFollowerConfig =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig"))
local SummonSwitchCooldown = require(BattleFolder:WaitForChild("SummonSwitchCooldown"))
local SummonEquipService = require(script.Parent:WaitForChild("SummonEquipService"))

local SummonDeathService = {}

local function battleHasSummonCombatants(session: any): boolean
	return type(session.summons) == "table" and #session.summons > 0
end

local function hasAliveSummon(session: any): boolean
	for _, rowAny in session.summons do
		local row = rowAny
		if type(row) == "table" and type((row :: any).hpCurrent) == "number" and (row :: any).hpCurrent > 0 then
			return true
		end
	end
	return false
end

local function scheduleDeathPresentationHold(session: any, holdEntId: string)
	local fadeSec = math.max(0.01, SummonFollowerConfig.get().clientSummonDeathFadeSec)
	session._deathPromoteOrbPresentationAtServerTime = Workspace:GetServerTimeNow() + fadeSec
	session._companionOrbHoldPresentSummonEntityId = holdEntId
end

local function pickDeadHoldEntityId(session: any): string?
	local ae = session.activeSummonEntityId
	if typeof(ae) == "string" and ae ~= "" then
		local row = session.summonById[ae]
		if row and type(row.hpCurrent) == "number" and row.hpCurrent <= 0 then
			return ae
		end
	end
	for _, r in session.summons do
		if type(r.hpCurrent) == "number" and r.hpCurrent <= 0 and typeof(r.summonEntityId) == "string" and r.summonEntityId ~= "" then
			return r.summonEntityId
		end
	end
	return nil
end

--- Called each damage pass from **`BattleSession`** when active companion may need auto-promotion or wipe.
function SummonDeathService.recoverActiveSummonIfDeadAfterDamage(session: any)
	if session.destroyed or session.playerDefeated then
		return
	end
	if not battleHasSummonCombatants(session) then
		return
	end
	if not hasAliveSummon(session) then
		local holdEntId = pickDeadHoldEntityId(session)
		if typeof(holdEntId) == "string" then
			scheduleDeathPresentationHold(session, holdEntId)
		end
		session:collapseSummonRosterExhausted()
		return
	end
	local activeId = session.activeSummonEntityId
	local activeRow = if activeId then session.summonById[activeId] else nil
	if activeRow and activeRow.hpCurrent > 0 then
		session:refreshBenchEntityIds()
		return
	end
	for _, row in session.summons do
		if row.hpCurrent > 0 then
			local outgoingDeadSnapshot = if type(activeId) == "string" then activeId else nil
			local r = SummonEquipService.trySwitchActiveEntity(session, row.summonEntityId, true, true)
			if r.ok then
				SummonSwitchCooldown.grantDeathPromoteManualBypassOnce(session.player)
				local fadeSec = math.max(0.01, SummonFollowerConfig.get().clientSummonDeathFadeSec)
				session._deathPromoteOrbPresentationAtServerTime = Workspace:GetServerTimeNow() + fadeSec
				if type(outgoingDeadSnapshot) == "string" and outgoingDeadSnapshot ~= "" then
					session._companionOrbHoldPresentSummonEntityId = outgoingDeadSnapshot
				end
			end
			return
		end
	end
	session:refreshBenchEntityIds()
end

return SummonDeathService
