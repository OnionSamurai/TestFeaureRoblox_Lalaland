--[[
	Listens for BattleDamageViz (server): floating red damage using shared DamageNumbers preset.
	Server fires to all clients; each client resolves hosts in Workspace (summon parts, monster tags)
	using `battleSessionId` from the payload when the local hand snapshot is for a different session.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SpawnNumberService = require(script.Parent.Parent.Parent:WaitForChild("DamageNumbers"):WaitForChild("SpawnNumberService"))
local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))
local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))

type DamageEventPayload = {
	isCritical: boolean?,
	battleSessionId: string?,
	recipientUserId: number?,
}

local QUEUE_STAGGER_SEC = 0.03
local FIXED_SLOT_X = 0

local pendingByKey: { [string]: { { amount: number, payload: DamageEventPayload? } } } = {}
local processingByKey: { [string]: boolean } = {}

local conn: RBXScriptConnection? = nil

--- Same owner resolution as **`BattleNetwork.findPlayerCompanionOrb`** / **`SummonSwitchOrbVfx`** (replicated parts).
local function findCompanionOrbForOwnerUserId(ownerUserId: number): BasePart?
	local folder = Workspace:FindFirstChild("SummonWorldVisuals")
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local fallbackByOwner: BasePart? = nil
	for _, ch in folder:GetChildren() do
		if not ch:IsA("BasePart") then
			continue
		end
		local p = ch :: BasePart
		local uid = p:GetAttribute("SummonOwnerUserId")
		if typeof(uid) ~= "number" or uid ~= ownerUserId then
			continue
		end
		if CollectionService:HasTag(p, "summon") then
			return p
		end
		if fallbackByOwner == nil then
			fallbackByOwner = p
		end
	end
	return fallbackByOwner
end

local function getSummonWorldPart(summonEntityId: string): BasePart?
	local folder = Workspace:FindFirstChild("SummonWorldVisuals")
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	for _, inst in folder:GetChildren() do
		if inst:IsA("BasePart") then
			local raw = inst:GetAttribute("SummonEntityId")
			local id = if typeof(raw) == "string" then raw elseif typeof(raw) == "number" then tostring(raw) else nil
			if id == summonEntityId then
				return inst
			end
		end
	end
	return nil
end

local function processQueue(
	key: string,
	spawnFn: (amount: number, slotX: number, payload: DamageEventPayload?) -> ()
)
	if processingByKey[key] then
		return
	end
	processingByKey[key] = true
	task.spawn(function()
		while true do
			local queue = pendingByKey[key]
			local entry = if queue and #queue > 0 then table.remove(queue, 1) else nil
			if not entry then
				break
			end
			spawnFn(entry.amount, FIXED_SLOT_X, entry.payload)
			task.wait(QUEUE_STAGGER_SEC)
		end
		processingByKey[key] = nil
	end)
end

local function enqueueAndRun(
	key: string,
	amount: number,
	payload: DamageEventPayload?,
	spawnFn: (amount: number, slotX: number, payload: DamageEventPayload?) -> ()
)
	pendingByKey[key] = pendingByKey[key] or {}
	table.insert(pendingByKey[key], { amount = amount, payload = payload })
	processQueue(key, spawnFn)
end

local function spawnOnMonsterTarget(targetId: string, amount: number, slotX: number, payload: DamageEventPayload?)
	local view = HandSessionStore.getBattleView()
	local sessionId: string? = if payload and typeof(payload.battleSessionId) == "string" and payload.battleSessionId ~= ""
		then payload.battleSessionId
		else view.battleSessionId
	local row = view.enemyByTargetId[targetId]
	local host = nil
	if row then
		host = MonsterEncounterHost.findMatchingHost({
			monsterId = row.monsterId,
			battleTargetId = row.battleTargetId,
			battleSessionId = sessionId,
		})
	end
	-- Fallback for race conditions where damage event arrives before store snapshot refresh.
	if not host then
		host = MonsterEncounterHost.findHostByBattleTargetIdAny(targetId, sessionId)
	end
	if not host then
		return
	end
	SpawnNumberService.spawnDetachedAtHostSnapshot(host, amount, {
		context = "monster",
		slotX = slotX,
		meta = payload,
	})
end

local function spawnOnPlayer(amount: number, slotX: number, payload: DamageEventPayload?)
	local meta = payload
	local recipientUid: number? = if meta and typeof(meta.recipientUserId) == "number" then meta.recipientUserId else nil
	local lp = Players.LocalPlayer
	local subjectPlayer: Player? = if recipientUid ~= nil then Players:GetPlayerByUserId(recipientUid) elseif lp then lp else nil

	local host: Instance? = nil
	local view = HandSessionStore.getBattleView()
	local activeSummonEntityId: string? = nil
	if subjectPlayer and lp and subjectPlayer == lp then
		activeSummonEntityId = view.activeSummonEntityId
	elseif subjectPlayer and recipientUid ~= nil then
		local folder = Workspace:FindFirstChild("SummonWorldVisuals")
		if folder and folder:IsA("Folder") then
			local companion = findCompanionOrbForOwnerUserId(recipientUid)
			if companion then
				local raw = companion:GetAttribute("SummonEntityId")
				activeSummonEntityId = if typeof(raw) == "string" and raw ~= ""
					then raw
					elseif typeof(raw) == "number" then tostring(raw)
					else nil
			end
		end
	end
	if typeof(activeSummonEntityId) == "string" and activeSummonEntityId ~= "" then
		local folder = Workspace:FindFirstChild("SummonWorldVisuals")
		if folder and folder:IsA("Folder") then
			for _, inst in folder:GetChildren() do
				if inst:IsA("BasePart") then
					local raw = inst:GetAttribute("SummonEntityId")
					local id = if typeof(raw) == "string" then raw elseif typeof(raw) == "number" then tostring(raw) else nil
					if id == activeSummonEntityId then
						host = inst
						break
					end
				end
			end
		end
	end
	if not host and recipientUid ~= nil then
		host = findCompanionOrbForOwnerUserId(recipientUid)
	end
	if not host then
		local char = if subjectPlayer then subjectPlayer.Character else nil
		host = char
	end
	if not host then
		return
	end
	local rootPart: BasePart? = nil
	if host:IsA("BasePart") then
		rootPart = host
	elseif host:IsA("Model") then
		rootPart = host.PrimaryPart or host:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	if not rootPart then
		return
	end
	local hitCFrame = rootPart.CFrame
	SpawnNumberService.spawnDetachedAtCFrame(hitCFrame, amount, {
		context = "player",
		slotX = slotX,
		meta = payload,
	})
end

local function spawnOnSummonEntity(summonEntityId: string, amount: number, slotX: number, payload: DamageEventPayload?)
	local host = getSummonWorldPart(summonEntityId)
	if not host then
		return
	end
	local hitCFrame = host.CFrame
	SpawnNumberService.spawnDetachedAtCFrame(hitCFrame, amount, {
		context = "summon",
		slotX = slotX,
		meta = payload,
	})
end

local function start()
	if conn then
		return
	end
	local ev = ReplicatedStorage:WaitForChild("BattleDamageViz") :: RemoteEvent
	conn = ev.OnClientEvent:Connect(function(target: any, amount: any, payload: any)
		if typeof(target) ~= "string" or typeof(amount) ~= "number" then
			return
		end
		local meta = if typeof(payload) == "table" then (payload :: DamageEventPayload) else nil
		local view = HandSessionStore.getBattleView()
		if target == "player" then
			enqueueAndRun("player", amount, meta, spawnOnPlayer)
		elseif getSummonWorldPart(target) ~= nil or view.summonByEntityId[target] ~= nil then
			enqueueAndRun(("summon:%s"):format(target), amount, meta, function(queuedAmount: number, slotX: number, queuedMeta: DamageEventPayload?)
				spawnOnSummonEntity(target, queuedAmount, slotX, queuedMeta)
			end)
		else
			enqueueAndRun(("monster:%s"):format(target), amount, meta, function(queuedAmount: number, slotX: number, queuedMeta: DamageEventPayload?)
				spawnOnMonsterTarget(target, queuedAmount, slotX, queuedMeta)
			end)
		end
	end)
end

local function stop()
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

return {
	start = start,
	stop = stop,
}
