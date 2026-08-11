--!strict
--[[
	Apply catalog modifiers to players (live admin). Routes by ModifierDef.scope.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ServerRoot = script.Parent.Parent.Parent
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local ModifierDefs = CatalogIndex.ModifierDefs
local ModifierRuntime = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Modifiers"):WaitForChild("Runtime"))
local ProfileServiceBootstrap = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService"))
local ProximityBattleBridge = require(ServerRoot:WaitForChild("Battle"):WaitForChild("ProximityBattleBridge"))
local LiveAdminConfig = require(ServerRoot:WaitForChild("config"):WaitForChild("LiveAdminConfig"))

export type ApplyRequest = {
	targetUserId: number,
	modifierId: string,
	durationPreset: string,
}

export type ApplyResult = {
	ok: boolean,
	code: string?,
	instanceId: string?,
}

local lastApplyAtByAdmin: { [number]: number } = {}

local ModifierApplyService = {}

local function rateLimited(admin: Player): boolean
	local now = os.clock()
	local last = lastApplyAtByAdmin[admin.UserId]
	if last and now - last < LiveAdminConfig.APPLY_COOLDOWN_SEC then
		return true
	end
	lastApplyAtByAdmin[admin.UserId] = now
	return false
end

local function ensureRewardInstances(battle: { [string]: any }): { any }
	local list = battle.rewardModifierInstances
	if type(list) ~= "table" then
		list = {}
		battle.rewardModifierInstances = list
	end
	return list
end

local function appendInstance(
	list: { any },
	modifierId: string,
	durationSec: number,
	source: string
): string
	local instanceId = HttpService:GenerateGUID(false)
	local row: ModifierRuntime.ModifierInstance = {
		instanceId = instanceId,
		modifierId = modifierId,
		appliedAtServerTime = Workspace:GetServerTimeNow(),
		durationSec = durationSec,
		source = source,
	}
	table.insert(list, row)
	return instanceId
end

local function syncRewardInstancesToSession(target: Player, instances: { any })
	local getSession = ProximityBattleBridge.getBattleSessionForPlayer
	local push = ProximityBattleBridge.pushBattleStateForPlayer
	if type(getSession) ~= "function" or type(push) ~= "function" then
		return
	end
	local session = getSession(target)
	if not session or session.destroyed then
		return
	end
	session.rewardModifierInstances = table.clone(instances)
	push(target)
end

local function applyRewardScope(target: Player, modifierId: string, durationSec: number): ApplyResult
	local profile = ProfileServiceBootstrap.Profiles[target]
	if not profile then
		return { ok = false, code = "NO_PROFILE" }
	end
	local data = profile.Data
	if type(data) ~= "table" then
		return { ok = false, code = "NO_PROFILE_DATA" }
	end
	if type(data.Battle) ~= "table" then
		data.Battle = {}
	end
	local battle = data.Battle :: { [string]: any }
	local list = ensureRewardInstances(battle)
	local instanceId = appendInstance(list, modifierId, durationSec, "live_admin")
	syncRewardInstancesToSession(target, list)
	return { ok = true, code = "OK", instanceId = instanceId }
end

local function applyPlayerScopeInBattle(target: Player, modifierId: string, durationSec: number): ApplyResult
	local getSession = ProximityBattleBridge.getBattleSessionForPlayer
	if type(getSession) ~= "function" then
		return { ok = false, code = "BATTLE_BRIDGE_UNAVAILABLE" }
	end
	local session = getSession(target)
	if not session or session.destroyed then
		return { ok = false, code = "NOT_IN_BATTLE" }
	end
	local bag = session.playerModifierInstances
	if type(bag) ~= "table" then
		bag = {}
		session.playerModifierInstances = bag
	end
	local instanceId = appendInstance(bag, modifierId, durationSec, "live_admin")
	local push = ProximityBattleBridge.pushBattleStateForPlayer
	if type(push) == "function" then
		push(target)
	end
	return { ok = true, code = "OK", instanceId = instanceId }
end

function ModifierApplyService.apply(_admin: Player, req: ApplyRequest): ApplyResult
	if rateLimited(_admin) then
		return { ok = false, code = "RATE_LIMITED" }
	end

	local target = Players:GetPlayerByUserId(req.targetUserId)
	if not target then
		return { ok = false, code = "TARGET_NOT_IN_SERVER" }
	end

	if type(req.modifierId) ~= "string" or req.modifierId == "" then
		return { ok = false, code = "INVALID_MODIFIER" }
	end
	if not CatalogIndex.exists("modifier", req.modifierId) then
		return { ok = false, code = "UNKNOWN_MODIFIER" }
	end

	local durationSec = LiveAdminConfig.presetToSeconds(req.durationPreset)
	if not durationSec then
		return { ok = false, code = "INVALID_DURATION" }
	end

	local def = ModifierDefs.get(req.modifierId)
	if not def then
		return { ok = false, code = "UNKNOWN_MODIFIER" }
	end

	if def.scope == "reward" then
		return applyRewardScope(target, req.modifierId, durationSec)
	end

	if def.scope == "player" then
		return applyPlayerScopeInBattle(target, req.modifierId, durationSec)
	end

	return { ok = false, code = "UNSUPPORTED_SCOPE" }
end

return ModifierApplyService
