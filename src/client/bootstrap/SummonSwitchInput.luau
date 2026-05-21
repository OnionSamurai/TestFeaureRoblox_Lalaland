--!strict
--[[
	Summon switch input (battle + overworld).

	**F** cycles: in battle through **loadout order** (all alive roster slots, same as overworld
	`__cycle_next__`); overworld uses `__cycle_next__` on `BattleSwitchSummon`.

	Do **not** bind 1/2/3 here: `HandApp` uses them for spell hotkeys in battle; keeping
	them free overworld avoids conflicting with other UI later. Use a future equip UI or
	alternate keys for direct slot picks.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local HandSessionStore = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("HandSessionStore"))
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))

local Log = DebugLog.scope("SummonSwitchInput")
local REMOTE_NAME = "BattleSwitchSummon"
local KEY_CYCLE = Enum.KeyCode.F
local INPUT_COOLDOWN = 0.2
local OOB_CYCLE_NEXT_TOKEN = "__cycle_next__"

local started = false
local janitor: any = nil
local remote: RemoteEvent? = nil
local lastFireAt = 0

local function canFire(): boolean
	local now = os.clock()
	if now - lastFireAt < INPUT_COOLDOWN then
		return false
	end
	lastFireAt = now
	return true
end

local function fireSwitch(targetId: string)
	if targetId == "" then
		return
	end
	if not canFire() then
		return
	end
	local ev = remote
	if not ev then
		return
	end
	ev:FireServer(HttpService:GenerateGUID(false), targetId)
end

--- Next alive summon entity in roster order (mirrors server `resolveOverworldNextSummonDefId`).
local function resolveNextBattleSummonEntityId(view: HandSessionStore.BattleView): string?
	local byId = view.summonByEntityId
	local aliveOrdered: { string } = {}
	local seenEntity: { [string]: boolean } = {}

	local function pushEntityForDef(defId: string)
		if defId == "" then
			return
		end
		for _, row in view.summons do
			if row.summonDefId == defId and typeof(row.summonEntityId) == "string" and row.summonEntityId ~= "" then
				local eid = row.summonEntityId
				if not seenEntity[eid] and typeof(row.hpCurrent) == "number" and row.hpCurrent > 0 then
					seenEntity[eid] = true
					table.insert(aliveOrdered, eid)
				end
				return
			end
		end
	end

	local roster = view.rosterSummonDefIds
	if roster and #roster > 0 then
		for _, defId in roster do
			if typeof(defId) == "string" then
				pushEntityForDef(defId)
			end
		end
	else
		for _, row in view.summons do
			local eid = row.summonEntityId
			if typeof(eid) == "string" and eid ~= "" and not seenEntity[eid] then
				if typeof(row.hpCurrent) == "number" and row.hpCurrent > 0 then
					seenEntity[eid] = true
					table.insert(aliveOrdered, eid)
				end
			end
		end
	end

	if #aliveOrdered == 0 then
		return nil
	end

	local aid = view.activeSummonEntityId
	local activeIdx = 0
	if typeof(aid) == "string" and aid ~= "" then
		for i, eid in aliveOrdered do
			if eid == aid then
				activeIdx = i
				break
			end
		end
	end
	local nextIdx = if activeIdx > 0 then ((activeIdx % #aliveOrdered) + 1) else 1
	return aliveOrdered[nextIdx]
end

local function switchToNextBench()
	local view = HandSessionStore.getBattleView()
	if not view.battleSessionId then
		-- Server resolves next target from authoritative profile loadout + current active summon.
		fireSwitch(OOB_CYCLE_NEXT_TOKEN)
		return
	end

	local cd = view.switchCooldownRemaining or 0
	local bypassCdOnce = view.switchCooldownBypassPending == true
	local byId = view.summonByEntityId
	local aid = view.activeSummonEntityId
	local activeRow = if typeof(aid) == "string" and aid ~= "" then byId[aid] else nil
	local activeDown = not activeRow or not (typeof(activeRow.hpCurrent) == "number" and activeRow.hpCurrent > 0)
	if cd > 0.05 and not activeDown and not bypassCdOnce then
		return
	end

	local targetId = resolveNextBattleSummonEntityId(view)
	if not targetId or targetId == "" or targetId == aid then
		return
	end
	fireSwitch(targetId)
end

local function start()
	if started then
		return
	end

	local ev = ReplicatedStorage:WaitForChild(REMOTE_NAME)
	if not ev:IsA("RemoteEvent") then
		Log:warn("switchInputRemoteInvalid", "BattleSwitchSummon found but is not a RemoteEvent")
		return
	end
	started = true
	remote = ev

	janitor = Janitor.new()
	janitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean)
			if gameProcessedEvent then
				return
			end
			if input.KeyCode == KEY_CYCLE then
				switchToNextBench()
			end
		end),
		"Disconnect"
	)
	Log:debug("switchInputStarted", "Summon switch input started", {
		key = "F cycle (roster / loadout)",
	})
end

return {
	start = start,
}
