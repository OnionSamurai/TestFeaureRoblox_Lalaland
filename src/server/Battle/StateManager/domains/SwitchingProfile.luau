--!strict
--[[
	**Summon switch–related session flags** (death‑promote **orb hold** cancellation).

	`BattleSession.applySummonBattleSwitch` already clears these on an intentional switch; this module is the
	single place for **manual** clears (e.g. dev tools, scripted bypass) so policy stays obvious.

	**Replicated orb attrs** (`SummonSwitchTransitionToken`, `SummonOutgoingDeadSwitch`) are written from
	**`BattleNetwork`** after sync — not here — because they need the live **`BasePart`** reference.
]]

local SwitchingProfile = {}

function SwitchingProfile.clearDeathPromoteOrbHold(session: any)
	if type(session) ~= "table" then
		return
	end
	session._deathPromoteOrbPresentationAtServerTime = nil
	session._companionOrbHoldPresentSummonEntityId = nil
end

return SwitchingProfile
