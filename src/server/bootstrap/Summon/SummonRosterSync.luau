--[[
	Pushes summon **collection + belt + active companion** to the client + handles belt equip/unequip.

	Profile keys: `Battle.ownedSummonIds`, `Battle.summonLoadoutIds`, `Battle.activeSummonId`.

	If **`ownedSummonIds`** is empty/absent → **normalized “owned”** for the UI falls back to **belt ids + active**
	(still filtered by summon defs); `devBypassOwnership` is **battle card** ownership only — it does **not**
	unlock every summon here.

	**`explorationEnergy*`** (+ belt `hpCurrent`/`hpMax`) are for **explorer HUD only** (`HandSessionStore.applyExplorationPartyMirror`);
	combat snapshots remain authoritative once a battle starts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local ServerRoot = script.Parent.Parent.Parent
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local SummonDefs = CatalogIndex.SummonDefs
local ProximityBattleBridge =
	require(ServerRoot:WaitForChild("Battle"):WaitForChild("ProximityBattleBridge"))
local ParticipantState = require(ServerRoot:WaitForChild("Battle"):WaitForChild("PlayerBattleParticipantState"))

local GET_NAME = "GetSummonRosterState"
local UPDATED_NAME = "SummonRosterStateUpdated"
local SET_BELT_NAME = "SummonRosterSetBelt"

local LAST_BELT_MUTATE_AT: { [Player]: number } = {}
local BELT_MUTATE_COOLDOWN_SEC = 0.15

export type SummonEntryDto = {
	id: string,
	label: string,
	worldVisualAsset: string?,
}

export type BeltSlotDto = {
	slotIndex: number,
	summonDefId: string,
	label: string,
	hpCurrent: number,
	hpMax: number,
}

local ProfilesRef: { [Player]: any }? = nil

local function combatHpMaxForSummonDef(summonDefId: string): number
	local sdef = SummonDefs.get(summonDefId)
	if not sdef then
		return 100
	end
	local hpM = (sdef :: any).combatHpMax
	return if type(hpM) == "number" then math.max(1, math.floor(hpM)) else 100
end

local function sortedStrings(ids: { string }): { string }
	local copy = table.clone(ids)
	table.sort(copy)
	return copy
end

local function normalizeOwnedIds(profile: any): { string }
	local battle = profile and profile.Data and profile.Data.Battle
	if type(battle) ~= "table" then
		return {}
	end
	local seen: { [string]: boolean } = {}
	local out: { string } = {}

	local function add(id: any)
		if type(id) ~= "string" or id == "" or seen[id] then
			return
		end
		if not SummonDefs.get(id) then
			return
		end
		seen[id] = true
		table.insert(out, id)
	end

	local rawOwned = battle.ownedSummonIds
	if type(rawOwned) == "table" then
		for _, id in rawOwned do
			add(id)
		end
	end

	if #out == 0 then
		local loadout = battle.summonLoadoutIds
		if type(loadout) == "table" then
			for _, id in loadout do
				add(id)
			end
		end
		add(battle.activeSummonId)
	end

	return sortedStrings(out)
end

local function playerOwnsSummonId(profile: any, summonDefId: string): boolean
	if summonDefId == "" or not SummonDefs.get(summonDefId) then
		return false
	end
	for _, id in normalizeOwnedIds(profile) do
		if id == summonDefId then
			return true
		end
	end
	return false
end

--- Work with up to three **fixed UI slots**, then flatten to contiguous `summonLoadoutIds` (no persistence of holes).
local function tripleFromLoadout(loadoutAny: any): { string? }
	local s: { string? } = { nil, nil, nil }
	if type(loadoutAny) == "table" then
		local tab = loadoutAny :: { any }
		for i = 1, math.min(3, #tab) do
			local id = tab[i]
			if type(id) == "string" and id ~= "" and SummonDefs.get(id) then
				s[i] = id
			end
		end
	end
	return s
end

local function compactTripleStableUnique(s: { string? }): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for i = 1, 3 do
		local id = s[i]
		if type(id) == "string" and id ~= "" and SummonDefs.get(id) and not seen[id] then
			seen[id] = true
			table.insert(out, id)
		end
	end
	return out
end

local function tripleStripSummon(s: { string? }, summonDefId: string)
	for i = 1, 3 do
		if s[i] == summonDefId then
			s[i] = nil
		end
	end
end

local function syncCompanionOrbNow(player: Player)
	--- Lazy require avoids load cycle: ProfileService → SummonRosterSync → … → ProfileService.
	local SWV = require(ServerRoot:WaitForChild("Battle"):WaitForChild("SummonWorldVisuals"))
	SWV.syncCompanionVisualNow(player)
end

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
	local inAliveBelt = false
	if type(active) == "string" and active ~= "" then
		for _, id in loadout do
			if id == active and ParticipantState.summonDefCombatAlive(battle, active) then
				inAliveBelt = true
				break
			end
		end
	end
	if inAliveBelt then
		return
	end
	ParticipantState.pickCompanionActiveSummonDef(battle)
end

local function isPlayerMidBattle(player: Player): boolean
	local fn = ProximityBattleBridge.isPlayerInBattle
	return fn ~= nil and fn(player)
end

local function buildPayload(player: Player, profile: any): { [string]: any }
	local battle = profile and profile.Data and profile.Data.Battle
	if type(battle) ~= "table" then
		battle = {}
	end

	local ownedIds = normalizeOwnedIds(profile)
	local entries: { SummonEntryDto } = {}
	for _, id in ownedIds do
		local def = SummonDefs.get(id)
		if def then
			local wav = (def :: any).worldVisualAsset
			table.insert(entries, {
				id = id,
				label = def.label,
				worldVisualAsset = if typeof(wav) == "string" and wav ~= "" then wav else nil,
			})
		end
	end

	local beltSlots: { BeltSlotDto } = {}
	local loadout = battle.summonLoadoutIds
	if type(loadout) == "table" then
		local vitTbl = battle.summonHpCurrentByDefId
		for i = 1, math.min(3, #loadout) do
			local id = loadout[i]
			if type(id) == "string" and id ~= "" then
				local def = SummonDefs.get(id)
				local hpMax = combatHpMaxForSummonDef(id)
				local hpCurrent = hpMax
				if type(vitTbl) == "table" then
					local stored = (vitTbl :: { [string]: any })[id]
					if type(stored) == "number" then
						hpCurrent = math.clamp(math.floor(stored), 0, hpMax)
					end
				end
				table.insert(beltSlots, {
					slotIndex = i,
					summonDefId = id,
					label = if def then def.label else id,
					hpCurrent = hpCurrent,
					hpMax = hpMax,
				})
			end
		end
	end

	local activeId = battle.activeSummonId
	local activeLabel = ""
	if type(activeId) == "string" and activeId ~= "" then
		local def = SummonDefs.get(activeId)
		activeLabel = if def then def.label else activeId
	end

	local loadoutClone: { string } = {}
	if type(loadout) == "table" then
		for _, id in loadout do
			if type(id) == "string" and id ~= "" then
				table.insert(loadoutClone, id)
			end
		end
	end

	local hpClone: { [string]: number } = {}
	local vitAny = battle.summonHpCurrentByDefId
	if type(vitAny) == "table" then
		for k, v in vitAny :: { [string]: any } do
			if type(k) == "string" and k ~= "" and type(v) == "number" then
				hpClone[k] = v
			end
		end
	end

	--- Lazy require: top-level `BattleProfile` would recurse with `ProfileService → SummonRosterSync → BattleProfile → ProfileService`.
	local BattleProfile = require(ServerRoot:WaitForChild("Battle"):WaitForChild("BattleProfile"))
	local sheet = BattleProfile.resolveBattleSheet(player, nil)

	local playerHpMax = battle.playerBattleHpMax
	local playerHpCurrent = battle.playerBattleHpCurrent

	return {
		ownedSummonIds = ownedIds,
		ownedEntries = entries,
		summonLoadoutIds = loadoutClone,
		summonHpCurrentByDefId = hpClone,
		beltSlots = beltSlots,
		activeSummonId = if type(activeId) == "string" then activeId else "",
		activeSummonLabel = activeLabel,
		devBypassOwnership = battle.devBypassOwnership == true,
		explorationEnergyMax = sheet.maxEnergy,
		explorationRegenPeriod = sheet.regenPeriod,
		playerBattleHpMax = if typeof(playerHpMax) == "number" and playerHpMax > 0
			then math.floor(playerHpMax)
			else nil,
		playerBattleHpCurrent = if typeof(playerHpCurrent) == "number" and playerHpCurrent >= 0
			then math.floor(playerHpCurrent)
			else nil,
	}
end

local function push(player: Player, profile: any)
	local updated = ReplicatedStorage:FindFirstChild(UPDATED_NAME)
	if not (updated and updated:IsA("RemoteEvent")) then
		return
	end
	(updated :: RemoteEvent):FireClient(player, buildPayload(player, profile))
end

local function tryEquipBeltSlot(player: Player, profile: any, slotIndex: number, summonDefId: string): (boolean, string)
	if isPlayerMidBattle(player) then
		return false, "in_battle"
	end
	if slotIndex < 1 or slotIndex > 3 then
		return false, "bad_slot"
	end
	if not playerOwnsSummonId(profile, summonDefId) then
		return false, "not_owned"
	end

	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		return false, "no_battle_bucket"
	end

	local s = tripleFromLoadout(battle.summonLoadoutIds)
	tripleStripSummon(s, summonDefId)
	s[slotIndex] = summonDefId
	battle.summonLoadoutIds = compactTripleStableUnique(s)
	if #battle.summonLoadoutIds > 3 then
		return false, "belt_overflow"
	end
	ParticipantState.notifySummonBeltEdited(battle)
	syncActiveWithBelt(battle)
	syncCompanionOrbNow(player)
	push(player, profile)
	return true, "ok"
end

local function tryClearBeltSlot(player: Player, profile: any, slotIndex: number): (boolean, string)
	if isPlayerMidBattle(player) then
		return false, "in_battle"
	end
	if slotIndex < 1 or slotIndex > 3 then
		return false, "bad_slot"
	end

	local battle = profile.Data.Battle
	if type(battle) ~= "table" then
		return false, "no_battle_bucket"
	end

	local s = tripleFromLoadout(battle.summonLoadoutIds)
	if type(s[slotIndex]) ~= "string" then
		return false, "slot_already_empty"
	end
	s[slotIndex] = nil
	local nextLoadout = compactTripleStableUnique(s)
	if #nextLoadout < 1 then
		return false, "belt_requires_one"
	end
	battle.summonLoadoutIds = nextLoadout
	ParticipantState.notifySummonBeltEdited(battle)
	syncActiveWithBelt(battle)
	syncCompanionOrbNow(player)
	push(player, profile)
	return true, "ok"
end

local mutateConn: RBXScriptConnection? = nil
local playerRemovingConn: RBXScriptConnection? = nil

local function start(Profiles: { [Player]: any })
	ProfilesRef = Profiles

	if mutateConn then
		mutateConn:Disconnect()
		mutateConn = nil
	end
	if playerRemovingConn then
		playerRemovingConn:Disconnect()
		playerRemovingConn = nil
	end

	local rf = ReplicatedStorage:FindFirstChild(GET_NAME)
	if rf and rf:IsA("RemoteFunction") then
		(rf :: RemoteFunction).OnServerInvoke = function(player: Player)
			local P = ProfilesRef
			local profile = if P then P[player] else nil
			if not profile then
				return nil
			end
			return buildPayload(player, profile)
		end
	end

	local evSet = ReplicatedStorage:FindFirstChild(SET_BELT_NAME)
	if evSet and evSet:IsA("RemoteEvent") then
		mutateConn = (evSet :: RemoteEvent).OnServerEvent:Connect(
			function(player: Player, requestId: any, op: any, slotIndex: any, summonDefId: any)
				local P = ProfilesRef
				local profile = if P then P[player] else nil
				if not profile then
					return
				end
				if typeof(requestId) ~= "string" or #requestId < 8 then
					return
				end
				local now = os.clock()
				local prev = LAST_BELT_MUTATE_AT[player]
				if prev and now - prev < BELT_MUTATE_COOLDOWN_SEC then
					return
				end

				local opStr = op
				if opStr ~= "equip" and opStr ~= "clear" then
					return
				end
				if typeof(slotIndex) ~= "number" then
					return
				end
				local slot = math.floor(slotIndex + 0.5)

				LAST_BELT_MUTATE_AT[player] = now

				if opStr == "equip" then
					local sid = summonDefId
					if typeof(sid) ~= "string" or sid == "" then
						return
					end
					tryEquipBeltSlot(player, profile, slot, sid)
				else
					tryClearBeltSlot(player, profile, slot)
				end
			end
		)
	end

	playerRemovingConn = Players.PlayerRemoving:Connect(function(player: Player)
		LAST_BELT_MUTATE_AT[player] = nil
	end)
end

local function onProfileLoaded(player: Player, profile: any)
	push(player, profile)
end

return {
	start = start,
	onProfileLoaded = onProfileLoaded,
	push = push,
}
