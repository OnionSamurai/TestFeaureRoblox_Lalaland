--[[
	JumpCoin debug logger.
	Logs the jump-reward flow to Output when enabled.
	Set ENABLED = true to diagnose why coins don't add on each jump.
]]

local DebugLog = {}

DebugLog.ENABLED = true -- Set to false to disable all logging

DebugLog.cooldownSec = 2
DebugLog.bonus = 50

local function formatPlayer(player: Player?): string
	if not player then
		return "nil"
	end
	return string.format("%s (UserId=%d)", player.Name, player.UserId)
end

local function log(category: string, message: string, ...)
	if not DebugLog.ENABLED then
		return
	end
	local args = { ... }
	local formatted = string.format("[JumpCoin:%s] %s", category, message)
	if #args > 0 then
		formatted = string.format(formatted, table.unpack(args))
	end
	print(formatted)
end

--- Call once at startup to confirm debug is active.
function DebugLog.startup()
	if DebugLog.ENABLED then
		log(
			"Debug",
			"JumpCoin debug ON - cooldown=%.2fs, bonus=%d; Server logs GRANTED/BLOCKED",
			DebugLog.cooldownSec,
			DebugLog.bonus
		)
	end
end

--- Configure server-authoritative values used in debug output.
function DebugLog.configure(cooldownSec: number, bonus: number)
	DebugLog.cooldownSec = cooldownSec
	DebugLog.bonus = bonus
end

--- Call when profile load starts for a player.
function DebugLog.profileLoadStart(player: Player)
	log("Profile", "Profile load START for %s", formatPlayer(player))
end

--- Call when profile load completes (success or fail).
function DebugLog.profileLoadDone(player: Player, success: boolean, waitTimeSec: number?)
	local status = success and "OK" or "FAILED"
	local extra = waitTimeSec and string.format(" (waited %.2fs)", waitTimeSec) or ""
	log("Profile", "Profile load %s for %s%s", status, formatPlayer(player), extra or "")
end

--- Call when server receives JumpForCoins RemoteEvent from client.
function DebugLog.jumpRequestReceived(player: Player)
	log("Jump", "JumpForCoins received from %s", formatPlayer(player))
end

--- Call with handleJump result. Makes GRANTED vs BLOCKED very clear.
function DebugLog.handleJumpResult(player: Player, lastJumpTime: number?, now: number, granted: boolean, newCoins: number?)
	if granted then
		log("Result", ">>> GRANTED +%d coins (total=%s) <<<", DebugLog.bonus, tostring(newCoins or "?"))
	else
		local elapsed = lastJumpTime and (now - lastJumpTime) or 0
		local needMore = math.max(0, DebugLog.cooldownSec - elapsed)
		log("Result", ">>> BLOCKED (cooldown) - elapsed=%.2fs, need %.2fs more <<<", elapsed, needMore)
	end
end

--- Call when coins are fired to client.
function DebugLog.coinsFiredToClient(player: Player, coins: number)
	log("Fire", "Sent to client: %d coins", coins)
end

--- Call when profile is nil in jump callback (unexpected).
function DebugLog.profileNilInCallback(player: Player)
	log("Jump", "WARN: profile is nil in jump callback for %s", formatPlayer(player))
end

return DebugLog
