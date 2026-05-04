--!strict
--[[
	Restore combat vitality (**session rows** + **profile belt map**) — **logical “not dead”** on server data.
	Optional heal effects can call **`DeathProfile`** afterward via **`recover…`** bundled in revive helpers below.
]]

local BattleFolder = script.Parent.Parent.Parent
local SummonReviveService = require(BattleFolder:WaitForChild("Summon"):WaitForChild("SummonReviveService"))
local DeathProfile = require(script.Parent:WaitForChild("DeathProfile"))

local ReviveProfile = {}

--- In-session: KO’d summons → full HP → **death recovery** recomputes active/bench (**returns** row count affected).
function ReviveProfile.reviveSessionSummonsClearDead(session: any): number
	if type(session) ~= "table" or type(session.summons) ~= "table" then
		return 0
	end
	local n = 0
	for _, rowAny in session.summons do
		local row = rowAny :: any
		if type(row) == "table" and type(row.hpMax) == "number" and type(row.hpCurrent) == "number" and row.hpCurrent <= 0 then
			row.hpCurrent = math.max(1, math.floor(row.hpMax))
			n += 1
		end
	end
	if n > 0 and type(session.seq) == "number" then
		session.seq += 1
	end
	DeathProfile.applyAfterSummonDamage(session)
	return n
end

--- Profile belt vitality + **`SummonEquipService`** + replica push (fountain parity).
function ReviveProfile.revivePlayerBeltVitality(profile: any, player: Player): boolean
	return SummonReviveService.reviveBeltVitalityAndEquipFromFountain(profile, player)
end

return ReviveProfile
