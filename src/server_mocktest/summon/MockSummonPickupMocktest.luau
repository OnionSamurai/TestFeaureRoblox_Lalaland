--!strict
--[[
	mocktest Summon pickups: **`mocksummon`** tag + optional `ProximityPrompt`; attribute **`Summon` = `A`|`B`|`C`**
	(or **`1`|`2`|`3`**) grants the matching def; legacy truthy **`SummonA` / `SummonB` / `SummonC`** still work (`MockSummonPartKeys`).

	Tag the instance in CollectionService (**exact name `mocksummon`**). Host = tagged BasePart or first descendant BasePart under a Model.

	Disable: Workspace `Mocktest_SummonMockPickup` = false (`MocktestPolicy`).
	Boot: `MockSummonPickupBoot.server.luau` (module name must differ from boot script — Rojo).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local MockSummonPartKeys = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mocktest"):WaitForChild("summon"):WaitForChild("MockSummonPartKeys")
)

local PROMPT_NAME = "SummonPickupPrompt"
local MOCK_TAG = "mocksummon"

local wired: { [Instance]: boolean } = {}
local _keepJanitor: any = nil
local _started = false

type ServerDeps = {
	SummonDefs: any,
	ProfileServiceBootstrap: any,
	ParticipantState: any,
	SummonRosterSync: any,
}

local serverDeps: ServerDeps? = nil

local function getServerDeps(): ServerDeps
	if serverDeps then
		return serverDeps
	end
	local serverRoot = ServerScriptService:WaitForChild("Server")
	local catalogIndex = require(serverRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
	serverDeps = {
		SummonDefs = catalogIndex.SummonDefs,
		ProfileServiceBootstrap =
			require(serverRoot:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService")),
		ParticipantState = require(serverRoot:WaitForChild("Battle"):WaitForChild("PlayerBattleParticipantState")),
		SummonRosterSync =
			require(serverRoot:WaitForChild("bootstrap"):WaitForChild("Summon"):WaitForChild("SummonRosterSync")),
	}
	return serverDeps
end

local function syncCompanionOrb(player: Player)
	local serverRoot = ServerScriptService:WaitForChild("Server")
	local SWV = require(serverRoot:WaitForChild("Battle"):WaitForChild("SummonWorldVisuals"))
	SWV.syncCompanionVisualNow(player)
end

local function appendUnique(list: { string }, id: string)
	for _, x in list do
		if x == id then
			return
		end
	end
	table.insert(list, id)
end

local function syncActiveWithBelt(battle: any, participantState: any)
	if type(battle) ~= "table" then
		return
	end
	local loadout = battle.summonLoadoutIds
	if type(loadout) ~= "table" or #loadout == 0 then
		battle.activeSummonId = ""
		return
	end
	local active = battle.activeSummonId
	local activeStillEligible = false
	if type(active) == "string" and active ~= "" then
		for _, id in loadout do
			if id == active and participantState.summonDefCombatAlive(battle, active) then
				activeStillEligible = true
				break
			end
		end
	end
	if activeStillEligible then
		return
	end
	participantState.pickCompanionActiveSummonDef(battle)
end

local function resolveHostPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		local primary = inst.PrimaryPart
		if primary and primary:IsA("BasePart") then
			return primary
		end
	end
	local inside = inst:FindFirstChildWhichIsA("BasePart", true)
	if inside then
		return inside
	end
	return inst:FindFirstAncestorWhichIsA("BasePart", true)
end

local function ensurePrompt(host: BasePart): ProximityPrompt
	local existing = host:FindFirstChild(PROMPT_NAME)
	if existing and existing:IsA("ProximityPrompt") then
		existing.Enabled = true
		existing.ObjectText = "Summon pickup"
		existing.ActionText = "Claim"
		existing.MaxActivationDistance = 14
		existing.RequiresLineOfSight = false
		return existing
	end

	local pp = Instance.new("ProximityPrompt")
	pp.Name = PROMPT_NAME
	pp.ObjectText = "Summon pickup"
	pp.ActionText = "Claim"
	pp.HoldDuration = 0
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = 14
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.Enabled = true
	pp.Parent = host
	return pp
end

local PROFILE_WAIT_STEP_SEC = 0.1
local PROFILE_WAIT_MAX_STEPS = 80

local function grantSummonDefsToProfileImpl(player: Player, defIds: { string })
	if #defIds == 0 then
		return
	end
	local deps = getServerDeps()
	local profile = deps.ProfileServiceBootstrap.Profiles[player]
	if not profile then
		return
	end

	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		battle = {}
		profile.Data.Battle = battle
	end

	local owned = battle.ownedSummonIds
	if type(owned) ~= "table" then
		owned = {}
		battle.ownedSummonIds = owned
	end

	local loadout = battle.summonLoadoutIds
	if type(loadout) ~= "table" then
		loadout = {}
		battle.summonLoadoutIds = loadout
	end

	local validGrant: { string } = {}
	for _, raw in defIds do
		local id = raw
		if type(id) == "string" and id ~= "" and deps.SummonDefs.get(id) then
			table.insert(validGrant, id)
		end
	end
	if #validGrant == 0 then
		warn(
			("[MockSummonPickupMocktest] no valid summon defs from pickup (check Summon attr on %s)"):format(
				player.Name
			)
		)
		return
	end

	for _, id in validGrant do
		appendUnique(owned, id)
	end
	for _, id in validGrant do
		if #loadout < 3 then
			appendUnique(loadout, id)
		end
	end

	deps.ParticipantState.notifySummonBeltEdited(battle)
	syncActiveWithBelt(battle, deps.ParticipantState)

	syncCompanionOrb(player)
	deps.SummonRosterSync.push(player, profile)
end

local function grantSummonDefsToProfile(player: Player, defIds: { string })
	local deps = getServerDeps()
	if deps.ProfileServiceBootstrap.Profiles[player] then
		grantSummonDefsToProfileImpl(player, defIds)
		return
	end
	task.spawn(function()
		for step = 1, PROFILE_WAIT_MAX_STEPS do
			if not player:IsDescendantOf(Players) then
				return
			end
			if deps.ProfileServiceBootstrap.Profiles[player] then
				grantSummonDefsToProfileImpl(player, defIds)
				return
			end
			task.wait(PROFILE_WAIT_STEP_SEC)
		end
		warn(
			("[MockSummonPickupMocktest] Profile not ready after %gs; summon grant skipped for %s"):format(
				PROFILE_WAIT_STEP_SEC * PROFILE_WAIT_MAX_STEPS,
				player.Name
			)
		)
	end)
end

local function connectHost(host: BasePart, rootDesc: Instance, janitor: any)
	local prompt = ensurePrompt(host)
	janitor:Add(
		prompt.Triggered:Connect(function(playerWhoTriggered: Player)
			local defs = MockSummonPartKeys.grantedDefIdsFromInstance(host)
			if #defs == 0 then
				defs = MockSummonPartKeys.grantedDefIdsFromInstance(rootDesc)
			end
			grantSummonDefsToProfile(playerWhoTriggered, defs)
		end),
		"Disconnect"
	)
end

local function wirePickup(rootDesc: Instance, janitor: any)
	local host = resolveHostPart(rootDesc)
	if not host then
		warn("[MockSummonPickupMocktest] mocksummon has no BasePart descendant:", rootDesc:GetFullName())
		return
	end
	if wired[host] then
		return
	end
	wired[host] = true

	connectHost(host, rootDesc, janitor)
	print(
		("[MockSummonPickupMocktest] wired ProximityPrompt on %s (tag root %s)"):format(
			host:GetFullName(),
			rootDesc:GetFullName()
		)
	)

	janitor:Add(
		rootDesc.Destroying:Connect(function()
			wired[host] = nil
		end)
	)
end

local function ensureMockTagRegistered()
	pcall(function()
		CollectionService:RegisterTag(MOCK_TAG)
	end)
end

local MockSummonPickupMocktest = {}

function MockSummonPickupMocktest.start()
	if _started then
		return
	end
	if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.SummonMockPickup) then
		warn(
			"[MockSummonPickupMocktest] disabled — check MocktestPolicy and Workspace `Mocktest_SummonMockPickup` (false/off = disabled)"
		)
		return
	end

	_started = true
	ensureMockTagRegistered()

	local janitor = Janitor.new()
	_keepJanitor = janitor

	local initial = CollectionService:GetTagged(MOCK_TAG)
	print(
		("[MockSummonPickupMocktest] started — CollectionService tag `%s` (%d instance(s) at boot)"):format(
			MOCK_TAG,
			#initial
		)
	)

	for _, inst in initial do
		wirePickup(inst, janitor)
	end
	janitor:Add(
		CollectionService:GetInstanceAddedSignal(MOCK_TAG):Connect(function(inst: Instance)
			wirePickup(inst, janitor)
		end)
	)
end

return MockSummonPickupMocktest
