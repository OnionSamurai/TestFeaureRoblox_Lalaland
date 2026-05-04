--!strict
--[[
	Remembers the last monster `battleTargetId` the player aimed at during battle
	(enemy-card drag hover or successful enemy play release). Consumed by
	`BattleCharacterFaceMonster`. Cleared automatically when battle session ends or changes.
]]

local lastBattleTargetId: string? = nil

local BattleLastEnemyTarget = {}

function BattleLastEnemyTarget.set(battleTargetId: string?)
	if typeof(battleTargetId) ~= "string" or battleTargetId == "" then
		return
	end
	lastBattleTargetId = battleTargetId
end

function BattleLastEnemyTarget.peek(): string?
	return lastBattleTargetId
end

function BattleLastEnemyTarget.clear()
	lastBattleTargetId = nil
end

return BattleLastEnemyTarget
