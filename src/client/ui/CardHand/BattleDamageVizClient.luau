--[[
	Listens for BattleDamageViz (server): floating red damage using shared DamageNumbers preset.
	"player" → on local character; "monster" → on tagged world monster matching session.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))
local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))

--- Same resolution as `bootstrap/DamageNumbers`: folder+`init` module **or** single ModuleScript `DamageNumbers`.
local function requireDamageNumbers(): any
	local clientRoot = script.Parent.Parent.Parent
	local node = clientRoot:FindFirstChild("DamageNumbers")
	if not node then
		node = clientRoot:WaitForChild("DamageNumbers", 8)
	end
	if not node then
		error("[BattleDamageVizClient] Client.DamageNumbers missing", 0)
	end
	if node:IsA("ModuleScript") then
		return require(node)
	end
	local initModule = node:FindFirstChild("init")
	if not initModule then
		initModule = node:FindFirstChild("Init")
	end
	if not initModule then
		initModule = node:WaitForChild("init", 5)
	end
	if not initModule then
		initModule = node:FindFirstChildWhichIsA("ModuleScript")
	end
	if not initModule then
		error("[BattleDamageVizClient] No ModuleScript under Client.DamageNumbers", 0)
	end
	return require(initModule)
end

local DamageNumbers = requireDamageNumbers()

type DamageEventPayload = {
	isCritical: boolean?,
}

local QUEUE_STAGGER_SEC = 0.03
local HORIZONTAL_SLOTS = { -0.55, 0.55, -1.05, 1.05, 0 }

local pendingByKey: { [string]: { { amount: number, payload: DamageEventPayload? } } } = {}
local processingByKey: { [string]: boolean } = {}

local DAMAGE_BEHAVIOR_MONSTER: any = {
	LifeTime = 0.85,
	RiseTime = 0.58,
	OffsetDistance = 3.8,
	FadeDelay = 0.46,
	FadeTime = 0.25,
	FadeColor3 = Color3.fromRGB(255, 120, 100),
	TextColor3 = Color3.fromRGB(255, 70, 78),
	StrokeColor3 = Color3.fromRGB(45, 10, 14),
	HighlightColor3 = Color3.fromRGB(255, 150, 158),
	BaseOffsetY = 4.0,
	TextSize = 34,
}

local DAMAGE_BEHAVIOR_PLAYER: any = {
	LifeTime = 0.9,
	RiseTime = 0.6,
	OffsetDistance = 3.2,
	FadeDelay = 0.48,
	FadeTime = 0.26,
	FadeColor3 = Color3.fromRGB(255, 115, 95),
	TextColor3 = Color3.fromRGB(255, 65, 72),
	StrokeColor3 = Color3.fromRGB(45, 10, 14),
	HighlightColor3 = Color3.fromRGB(255, 150, 158),
	BaseOffsetY = 2.75,
	TextSize = 32,
}

local CRITICAL_BEHAVIOR: any = {
	LifeTime = 1.15,
	RiseTime = 0.75,
	OffsetDistance = 4.5,
	FadeDelay = 0.55,
	FadeTime = 0.35,
	FadeColor3 = Color3.fromRGB(255, 120, 95),
	TextSize = 40,
	RainbowFlicker = true,
	RainbowFlickerSpeed = 2.2,
	WiggleAmplitude = 8,
	WiggleFrequency = 16,
}

local conn: RBXScriptConnection? = nil

local function processQueue(
	key: string,
	spawnFn: (amount: number, slotX: number, payload: DamageEventPayload?) -> ()
)
	if processingByKey[key] then
		return
	end
	processingByKey[key] = true
	task.spawn(function()
		local slot = 1
		while true do
			local queue = pendingByKey[key]
			local entry = if queue and #queue > 0 then table.remove(queue, 1) else nil
			if not entry then
				break
			end
			local slotX = HORIZONTAL_SLOTS[slot]
			slot = (slot % #HORIZONTAL_SLOTS) + 1
			spawnFn(entry.amount, slotX, entry.payload)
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
	local row = view.enemyByTargetId[targetId]
	local host = nil
	if row then
		host = MonsterEncounterHost.findMatchingHost({
			monsterId = row.monsterId,
			battleTargetId = row.battleTargetId,
			battleSessionId = view.battleSessionId,
		})
	end
	-- Fallback for race conditions where damage event arrives before store snapshot refresh.
	if not host then
		host = MonsterEncounterHost.findHostByBattleTargetIdAny(targetId, view.battleSessionId)
	end
	if not host then
		return
	end
	local behavior = table.clone(DAMAGE_BEHAVIOR_MONSTER)
	behavior.BaseOffsetX = slotX
	if payload and payload.isCritical then
		for k, v in CRITICAL_BEHAVIOR do
			behavior[k] = v
		end
		DamageNumbers.spawn(host, amount, "CriticalDamage", behavior)
	else
		DamageNumbers.spawn(host, amount, "NormalDamage", behavior)
	end
end

local function spawnOnPlayer(amount: number, slotX: number, payload: DamageEventPayload?)
	local char = Players.LocalPlayer.Character
	if not char then
		return
	end
	local behavior = table.clone(DAMAGE_BEHAVIOR_PLAYER)
	behavior.BaseOffsetX = slotX
	if payload and payload.isCritical then
		for k, v in CRITICAL_BEHAVIOR do
			behavior[k] = v
		end
		DamageNumbers.spawn(char, amount, "CriticalDamage", behavior)
	else
		DamageNumbers.spawn(char, amount, "NormalDamage", behavior)
	end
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
		if target == "player" then
			enqueueAndRun("player", amount, meta, spawnOnPlayer)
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
