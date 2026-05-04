--!strict
--[[
	Facade for **skill effects** + higher-level callers. Sub-domains (**profiles**):

	- **`StateManager.Death`** — summon KO promotion / wipe (**server truth**).
	- **`StateManager.Revive`** — restore vitality / logical “alive” summon state.
	- **`StateManager.Stun`** — debuff strip + skill/spell **lock timestamps** (**server truth**).
	- **`StateManager.Switching`** — session **death-promote orb hold** fields (manual clear; replicated orb attrs remain **`BattleNetwork`**).

	Design — **authority vs cosmetics**
	------------------------------------------------------------
	|**Keep on server**|**Keep on clients (never authoritative)**|
	|HP, active summon id after KO, wipe hand, timers that gate combat fairness|Ghost fade/sink meshes, eased transparency, decals|
	|`SummonOutgoingDeadSwitch` / transition **tokens as hints** tied to orb `SetAttribute`|`SummonVisualSmoother`, `SummonSwitchOrbVfx`|

	Clients should treat **`ReplicatedStorage` + replicated instances** as **telemetry for art**, not gameplay verdicts.

	Heal helpers stay **flat** on `StateManager` for **`SkillExecutor`** compatibility (`stateManager.applyHealToPlayer`).
]]

local Players = game:GetService("Players")

local domains = script.Parent:WaitForChild("domains")
local DeathProfile = require(domains:WaitForChild("DeathProfile"))
local ReviveProfile = require(domains:WaitForChild("ReviveProfile"))
local StunProfile = require(domains:WaitForChild("StunProfile"))
local SwitchingProfile = require(domains:WaitForChild("SwitchingProfile"))

export type DeathModule = typeof(DeathProfile)
export type ReviveModule = typeof(ReviveProfile)
export type StunModule = typeof(StunProfile)
export type SwitchingModule = typeof(SwitchingProfile)

local StateManager = {
	Death = DeathProfile,
	Revive = ReviveProfile,
	Stun = StunProfile,
	Switching = SwitchingProfile,
}

function StateManager.getMissingPlayerHp(session: any): number
	local maxHp = math.max(1, session.playerHpMax or 1)
	local currentHp = math.clamp(session.playerHpCurrent or maxHp, 0, maxHp)
	return math.max(0, maxHp - currentHp)
end

function StateManager.applyHealToPlayer(session: any, amount: number): number
	local maxHp = math.max(1, session.playerHpMax or 1)
	local currentHp = math.clamp(session.playerHpCurrent or maxHp, 0, maxHp)
	local add = math.max(0, math.floor(amount + 0.5))
	local nextHp = math.clamp(currentHp + add, 0, maxHp)
	session.playerHpCurrent = nextHp
	return nextHp - currentHp
end

local function applyHealToHumanoid(humanoid: Humanoid, amount: number): number
	local add = math.max(0, math.floor(amount + 0.5))
	if add <= 0 then
		return 0
	end
	local before = humanoid.Health
	humanoid.Health = math.clamp(before + add, 0, humanoid.MaxHealth)
	return math.max(0, humanoid.Health - before)
end

local function applyHealToSummon(session: any, summonEntityId: string, amount: number): number
	local byId = session.summonById
	if typeof(byId) ~= "table" then
		return 0
	end
	local sum = (byId :: any)[summonEntityId]
	if not sum or typeof(sum.hpCurrent) ~= "number" or typeof(sum.hpMax) ~= "number" then
		return 0
	end
	if sum.hpCurrent <= 0 then
		return 0
	end
	local add = math.max(0, math.floor(amount + 0.5))
	if add <= 0 then
		return 0
	end
	local before = sum.hpCurrent
	sum.hpCurrent = math.clamp(before + add, 0, math.max(1, sum.hpMax))
	return sum.hpCurrent - before
end

function StateManager.applyHealToResolvedTarget(session: any, amount: number, resolvedTarget: any): number
	local kind = if resolvedTarget and typeof(resolvedTarget.kind) == "string" then resolvedTarget.kind else "self"
	if kind == "self" then
		return StateManager.applyHealToPlayer(session, amount)
	end
	if kind == "ally" then
		local sEnt = if resolvedTarget then resolvedTarget.summonEntityId else nil
		if typeof(sEnt) == "string" and sEnt ~= "" then
			return applyHealToSummon(session, sEnt, amount)
		end
		local allyUserId = if resolvedTarget then resolvedTarget.allyUserId else nil
		if typeof(allyUserId) == "number" then
			local allyPlayer = Players:GetPlayerByUserId(math.floor(allyUserId))
			local allyCharacter = if allyPlayer then allyPlayer.Character else nil
			local allyHumanoid = if allyCharacter then allyCharacter:FindFirstChildOfClass("Humanoid") else nil
			if allyHumanoid then
				return applyHealToHumanoid(allyHumanoid, amount)
			end
		end
		return 0
	end
	return StateManager.applyHealToPlayer(session, amount)
end

--- @[flat] Thin alias for **`Death.applyAfterSummonDamage`**.
function StateManager.applySummonDeathRecoveryAfterDamage(session: any)
	DeathProfile.applyAfterSummonDamage(session)
end

--- @[flat]
function StateManager.reviveSessionSummonsClearDead(session: any): number
	return ReviveProfile.reviveSessionSummonsClearDead(session)
end

--- @[flat]
function StateManager.revivePlayerBeltVitality(profile: any, player: Player): boolean
	return ReviveProfile.revivePlayerBeltVitality(profile, player)
end

--- @[flat]
function StateManager.clearPlayerDebuffs(session: any, dispelTags: { string }?): number
	return StunProfile.clearPlayerDebuffs(session, dispelTags)
end

return StateManager
