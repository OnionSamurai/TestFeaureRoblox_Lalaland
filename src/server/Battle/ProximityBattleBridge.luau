--!strict
--[[
	Mutable bridge populated by `BattleNetwork.start()` so other server modules can start
	a battle session from world proximity without circular requires.
]]

export type ProximityBattleBridgeApi = {
	tryStartSessionFromRadiusSpawn: ((Player, string?, any) -> string?)?,
	isPlayerInBattle: ((Player) -> boolean)?,
	buildSnapshotForWinner: ((string, Player) -> any)?,
}

local ProximityBattleBridge: ProximityBattleBridgeApi = {
	tryStartSessionFromRadiusSpawn = nil,
	isPlayerInBattle = nil,
	buildSnapshotForWinner = nil,
}

return ProximityBattleBridge
