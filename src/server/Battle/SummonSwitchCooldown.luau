--!strict
--[[
	Single summon-switch cooldown per `Player`: applies to overworld profile switch and in-battle `trySwitchSummon`.
	Uses `Workspace:GetServerTimeNow()` so `summonRoster.switchCooldownRemaining` matches enforcement.
]]

local Workspace = game:GetService("Workspace")

export type Api = {
	SUMMON_SWITCH_COOLDOWN_SEC: number,
	canSwitchNow: (player: Player) -> boolean,
	noteSuccessfulSwitch: (player: Player) -> (),
	remainingSec: (player: Player) -> number,
	clearPlayer: (player: Player) -> (),
}

local SUMMON_SWITCH_COOLDOWN_SEC = 6

local nextAllowedServerTimeByPlayer: { [Player]: number } = {}

local function canSwitchNow(player: Player): boolean
	local t = nextAllowedServerTimeByPlayer[player]
	if not t then
		return true
	end
	return Workspace:GetServerTimeNow() >= t
end

local function remainingSec(player: Player): number
	local t = nextAllowedServerTimeByPlayer[player]
	if not t then
		return 0
	end
	return math.max(0, t - Workspace:GetServerTimeNow())
end

local function noteSuccessfulSwitch(player: Player)
	nextAllowedServerTimeByPlayer[player] = Workspace:GetServerTimeNow() + SUMMON_SWITCH_COOLDOWN_SEC
end

local function clearPlayer(player: Player)
	nextAllowedServerTimeByPlayer[player] = nil
end

return {
	SUMMON_SWITCH_COOLDOWN_SEC = SUMMON_SWITCH_COOLDOWN_SEC,
	canSwitchNow = canSwitchNow,
	noteSuccessfulSwitch = noteSuccessfulSwitch,
	remainingSec = remainingSec,
	clearPlayer = clearPlayer,
} :: Api
