--!strict
--[[
	mocktest Summon pickups: **`mocksummon`** tag + optional `ProximityPrompt`; attribute **`Summon` = `A`|`B`|`C`**
	(or **`1`|`2`|`3`**) grants the matching def; legacy truthy **`SummonA` / `SummonB` / `SummonC`** still work (`MockSummonPartKeys`).

	If no child **`SummonPickupPrompt`** exists yet, one is inserted on the pickup **BasePart** (the tagged
	part itself, else the **first descendant** `BasePart` under a tagged Model/Folder).

	Workspace **`Mocktest_SummonMockPickup = false`** disables (`MocktestPolicy`). Feature only starts when
	**`MocktestEntry.server`** runs (**`server_mocktest`** mapped in your Rojo project).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local ServerRoot = ServerScriptService:WaitForChild("Server")
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs

local ProfileServiceBootstrap =
	require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Core"):WaitForChild("ProfileService"))
local ParticipantState =
	require(ServerRoot:WaitForChild("Battle"):WaitForChild("PlayerBattleParticipantState"))
local SummonRosterSync = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("Summon"):WaitForChild("SummonRosterSync"))

local MockSummonPartKeys = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mocktest"):WaitForChild("MockSummonPartKeys")
)

local PROMPT_NAME = "SummonPickupPrompt"
local MOCK_TAG = "mocksummon"

local wired: { [Instance]: boolean } = {}

local function syncCompanionOrb(player: Player)
	local SWV = require(ServerRoot:WaitForChild("Battle"):WaitForChild("SummonWorldVisuals"))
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

-- Keep current active companion unless it is no longer a valid alive belt member.
local function syncActiveWithBelt(battle: any)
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
			if id == active and ParticipantState.summonDefCombatAlive(battle, active) then
				activeStillEligible = true
				break
			end
		end
	end
	if activeStillEligible then
		return
	end
	ParticipantState.pickCompanionActiveSummonDef(battle)
end

local function resolveHostPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	--- Tag is usually on a **Model**/Folder; geometry lives under it — ancestors are not the mesh.
	local inside = inst:FindFirstDescendantWhichIsA("BasePart")
	if inside then
		return inside
	end
	return inst:FindFirstAncestorWhichIsA("BasePart", true)
end

local function ensurePrompt(host: BasePart): ProximityPrompt
	local existing = host:FindFirstChild(PROMPT_NAME)
	if existing and existing:IsA("ProximityPrompt") then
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
	pp.Parent = host
	return pp
end

local PROFILE_WAIT_STEP_SEC = 0.1
local PROFILE_WAIT_MAX_STEPS = 80

local function grantSummonDefsToProfileImpl(player: Player, defIds: { string })
	if #defIds == 0 then
		return
	end
	local profile = ProfileServiceBootstrap.Profiles[player]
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
		if type(id) == "string" and id ~= "" and SummonDefs.get(id) then
			table.insert(validGrant, id)
		end
	end
	if #validGrant == 0 then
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

	--- Same bookkeeping as **`SummonRosterSync`**: clear explicit-empty suppression and prune stray vitality keys.
	ParticipantState.notifySummonBeltEdited(battle)
	syncActiveWithBelt(battle)

	syncCompanionOrb(player)
	SummonRosterSync.push(player, profile)
end

--- Profile may still be loading when the prompt fires (`Profiles[player]` nil). Retry briefly instead of silently no-op.
local function grantSummonDefsToProfile(player: Player, defIds: { string })
	if ProfileServiceBootstrap.Profiles[player] then
		grantSummonDefsToProfileImpl(player, defIds)
		return
	end
	task.spawn(function()
		for step = 1, PROFILE_WAIT_MAX_STEPS do
			if not player:IsDescendantOf(Players) then
				return
			end
			if ProfileServiceBootstrap.Profiles[player] then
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

	janitor:Add(
		rootDesc.Destroying:Connect(function()
			wired[host] = nil
		end)
	)
end

local MockSummonPickupMocktest = {}

local _keepJanitor: any = nil

function MockSummonPickupMocktest.start()
	local janitor = Janitor.new()
	_keepJanitor = janitor

	for _, inst in CollectionService:GetTagged(MOCK_TAG) do
		wirePickup(inst, janitor)
	end
	janitor:Add(
		CollectionService:GetInstanceAddedSignal(MOCK_TAG):Connect(function(inst: Instance)
			wirePickup(inst, janitor)
		end)
	)
end

return MockSummonPickupMocktest
