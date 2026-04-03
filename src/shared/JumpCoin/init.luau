--[[
	JumpCoin: Pure logic for jump reward (50 coins per jump).
	Testable in Lune; no game/workspace dependencies.
	Logic lives in init to avoid recursive require (init -> JumpCoin -> init).
]]

local JumpCoin = {}

JumpCoin.DEFAULT_BONUS = 50
JumpCoin.DEFAULT_COOLDOWN_SEC = 2

--- Add coins to player data. Mutates data in place and returns new total.
--- @param data table
--- @param amount number Must be > 0
--- @return number New Coins total
function JumpCoin.addCoins(data: { Coins: number }, amount: number): number
	if type(amount) ~= "number" or amount <= 0 then
		error("addCoins: amount must be a positive number")
	end
	if data.Coins == nil then
		data.Coins = 0
	end
	data.Coins = data.Coins + amount
	return data.Coins
end

--- Check if enough time has passed since last jump to grant reward.
--- @param lastJumpTime number os.clock() when last jump was granted
--- @param cooldownSec number Cooldown in seconds; 0 = no cooldown
--- @param now number Current time (os.clock()); injectable for tests
--- @return boolean
function JumpCoin.canGrantJumpReward(lastJumpTime: number?, cooldownSec: number, now: number): boolean
	if cooldownSec <= 0 then
		return true
	end
	if lastJumpTime == nil then
		return true
	end
	return (now - lastJumpTime) >= cooldownSec
end

--- Handle a jump event: check cooldown, grant coins if allowed, return new lastJumpTime.
--- Caller (bootstrap or test) provides profile and now; injectable for tests.
--- @param profile table Profile with Data.Coins
--- @param lastJumpTime number? os.clock() when last jump was granted
--- @param now number Current time (os.clock()); injectable for tests
--- @param cooldownSec number Server-authoritative cooldown in seconds
--- @param bonus number Server-authoritative coin reward amount
--- @return number? New lastJumpTime (now if granted, else unchanged)
--- @return boolean Whether coins were granted
function JumpCoin.handleJump(
	profile: { Data: { Coins: number } },
	lastJumpTime: number?,
	now: number,
	cooldownSec: number,
	bonus: number
): (number?, boolean)
	if not JumpCoin.canGrantJumpReward(lastJumpTime, cooldownSec, now) then
		return lastJumpTime, false
	end
	JumpCoin.addCoins(profile.Data, bonus)
	return now, true
end

return JumpCoin
