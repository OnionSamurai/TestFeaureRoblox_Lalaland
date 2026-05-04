--!strict
--[[
	**Server-authoritative** summon KO handoff (**who is active**, roster wipe, **orb presentation hold timestamps**).

	Clients only **read replicated orb attrs** / tokens and run **`SummonVisualSmoother`** — they never decide promotions.
]]

local BattleFolder = script.Parent.Parent.Parent
local SummonDeathService = require(BattleFolder:WaitForChild("Summon"):WaitForChild("SummonDeathService"))

local DeathProfile = {}

function DeathProfile.applyAfterSummonDamage(session: any)
	SummonDeathService.recoverActiveSummonIfDeadAfterDamage(session)
end

return DeathProfile
