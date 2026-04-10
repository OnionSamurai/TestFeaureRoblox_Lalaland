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

local RED_TO_MONSTER: any = {
	TextColor3 = Color3.fromRGB(255, 40, 48),
	StrokeColor3 = Color3.fromRGB(45, 10, 14),
	HighlightColor3 = Color3.fromRGB(255, 150, 158),
	BaseOffsetY = 4.0,
	TextSize = 34,
}

local RED_TO_PLAYER: any = {
	TextColor3 = Color3.fromRGB(255, 40, 48),
	StrokeColor3 = Color3.fromRGB(45, 10, 14),
	HighlightColor3 = Color3.fromRGB(255, 150, 158),
	BaseOffsetY = 2.75,
	TextSize = 32,
}

local conn: RBXScriptConnection? = nil

local function spawnOnMonsterTarget(targetId: string, amount: number)
	local view = HandSessionStore.getBattleView()
	local row = view.enemyByTargetId[targetId]
	if not row then
		return
	end
	local host = MonsterEncounterHost.findMatchingHost({
		monsterId = row.monsterId,
		battleTargetId = row.battleTargetId,
		battleSessionId = view.battleSessionId,
	})
	if not host then
		return
	end
	DamageNumbers.spawn(host, amount, "NormalDamage", RED_TO_MONSTER)
end

local function spawnOnPlayer(amount: number)
	local char = Players.LocalPlayer.Character
	if not char then
		return
	end
	DamageNumbers.spawn(char, amount, "NormalDamage", RED_TO_PLAYER)
end

local function start()
	if conn then
		return
	end
	local ev = ReplicatedStorage:WaitForChild("BattleDamageViz") :: RemoteEvent
	conn = ev.OnClientEvent:Connect(function(target: any, amount: any)
		if typeof(target) ~= "string" or typeof(amount) ~= "number" then
			return
		end
		if target == "player" then
			spawnOnPlayer(amount)
		else
			spawnOnMonsterTarget(target, amount)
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
