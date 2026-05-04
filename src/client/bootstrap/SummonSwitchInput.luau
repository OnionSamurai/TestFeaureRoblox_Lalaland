--!strict
--[[
	Summon switch input (battle + overworld).

	**F** cycles: in battle through bench entity ids; overworld through profile loadout
	(`__cycle_next__` on `BattleSwitchSummon`).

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
local battleJBenchPickCount = 0
local battleJBenchSessionId: string? = nil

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

local function switchToNextBench()
	local view = HandSessionStore.getBattleView()
	if not view.battleSessionId then
		-- Server resolves next target from authoritative profile loadout + current active summon.
		fireSwitch(OOB_CYCLE_NEXT_TOKEN)
		return
	end

	local bench = view.benchSummonEntityIds
	local byId = view.summonByEntityId
	if not bench or #bench == 0 then
		return
	end
	local alive: { string } = {}
	for _, eid in bench do
		if typeof(eid) == "string" and eid ~= "" then
			local row = byId[eid]
			if row and typeof(row.hpCurrent) == "number" and row.hpCurrent > 0 then
				table.insert(alive, eid)
			end
		end
	end
	if #alive == 0 then
		return
	end
	local sid = view.battleSessionId
	if sid ~= battleJBenchSessionId then
		battleJBenchSessionId = sid
		battleJBenchPickCount = 0
	end
	local cd = view.switchCooldownRemaining or 0
	local bypassCdOnce = view.switchCooldownBypassPending == true
	local aid = view.activeSummonEntityId
	local activeRow = if typeof(aid) == "string" and aid ~= "" then byId[aid] else nil
	local activeDown = not activeRow or not (typeof(activeRow.hpCurrent) == "number" and activeRow.hpCurrent > 0)
	if cd > 0.05 and not activeDown and not bypassCdOnce then
		return
	end
	battleJBenchPickCount += 1
	local idx = ((battleJBenchPickCount - 1) % #alive) + 1
	fireSwitch(alive[idx])
end

local function start()
	if started then
		return
	end
	started = true

	local ev = ReplicatedStorage:WaitForChild(REMOTE_NAME, 10)
	if not ev or not ev:IsA("RemoteEvent") then
		Log:warn("switchInputRemoteMissing", "BattleSwitchSummon remote missing; switch input not started")
		return
	end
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
		key = "F cycle (bench / loadout)",
	})
end

return {
	start = start,
}
