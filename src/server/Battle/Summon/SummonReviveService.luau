--!strict
--[[
	Belt summon **revive** (fountain etc.): restore vitality, then **`SummonEquipService`** picks **`activeSummonId`**,
	sync companion orb + roster push.
]]

local ServerRoot = script.Parent.Parent.Parent
local BattleFolder = script.Parent.Parent

local ParticipantState = require(BattleFolder:WaitForChild("PlayerBattleParticipantState"))
local SummonWorldVisuals = require(BattleFolder:WaitForChild("SummonWorldVisuals"))
local SummonRosterSync =
	require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Summon"):WaitForChild("SummonRosterSync"))
local SummonEquipService = require(script.Parent:WaitForChild("SummonEquipService"))

local SummonReviveService = {}

function SummonReviveService.reviveBeltVitalityAndEquipFromFountain(profile: any, player: Player): boolean
	local battle = profile and profile.Data and profile.Data.Battle
	if type(battle) ~= "table" then
		return false
	end
	local ok = ParticipantState.reviveBeltSummonVitalityToFull(battle)
	SummonEquipService.equipCompanionAfterVitalityRefresh(battle)
	SummonWorldVisuals.syncCompanionVisualNow(player)
	SummonRosterSync.push(player, profile)
	return ok
end

return SummonReviveService
