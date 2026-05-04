--!strict
--[[
	MOCKTEST (temporary): keyboard trigger for damage number previews on local character.

	Keys:
	- Z = normal damage number (`DamageNumbersConfig.spawnService.movementByContext`)
	- X = critical damage number (`spawnService.criticalSpawnWiggle` + `criticalSpawnPresentation` + gradients)
	- C = coin value number
	- V = toggle crit wiggle **trace** ON/OFF (prints `=== Crit wiggle trace: ON/OFF ===` in Client Output; no character needed)

	Disable:
	- Workspace attribute `Mocktest_DamageNumberKeys` = false (see `MocktestPolicy`).

	Trace filter: `Shared/Debug/DebugTraceGate.luau` — Workspace `DebugTraceChannels` CSV (see that file).
	Crit-only helpers: `Shared/Debug/CritWiggleDebugTrace.luau`.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.DamageNumberKeys) then
	return
end

local function resolveDamageNumbersNode(): Instance
	local playerScripts = Players.LocalPlayer:WaitForChild("PlayerScripts")
	local clientRoot = playerScripts:FindFirstChild("Client")
	if not clientRoot then
		-- Fallback for alternative trees; do not WaitForChild forever in mocktest.
		clientRoot = ReplicatedStorage:FindFirstChild("Client")
	end
	if not clientRoot then
		error("[DamageNumberKeysMocktest] Client root not found (PlayerScripts.Client / ReplicatedStorage.Client)", 0)
	end
	local node = clientRoot:FindFirstChild("DamageNumbers")
	if not node then
		error("[DamageNumberKeysMocktest] Client.DamageNumbers missing", 0)
	end
	return node
end

local function requireModuleFromDamageNumbers(moduleName: string): any
	local damageNumbersNode = resolveDamageNumbersNode()
	local node = damageNumbersNode:FindFirstChild(moduleName)
	if not node or not node:IsA("ModuleScript") then
		error(("[DamageNumberKeysMocktest] Missing module DamageNumbers/%s"):format(moduleName), 0)
	end
	return require(node)
end

local function requireDamageNumbers(): any
	local node = resolveDamageNumbersNode()
	if node:IsA("ModuleScript") then
		return require(node)
	end
	local initModule = node:FindFirstChild("init") or node:FindFirstChild("Init")
	if not initModule then
		initModule = node:FindFirstChildWhichIsA("ModuleScript")
	end
	if not initModule or not initModule:IsA("ModuleScript") then
		error("[DamageNumberKeysMocktest] No DamageNumbers init ModuleScript found", 0)
	end
	return require(initModule)
end

local SpawnNumberService = requireModuleFromDamageNumbers("SpawnNumberService")
local DamageNumbers = requireDamageNumbers()
local CritWiggleDebugTrace = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("CritWiggleDebugTrace")
)
local DebugTraceGate = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugTraceGate"))

local janitor = Janitor.new()
local rng = Random.new()
local COOLDOWN_SEC = 0.05
local lastAt = 0
local warnedNoHost = false

local function getLocalHost(): BasePart?
	local character = Players.LocalPlayer.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	if character.PrimaryPart then
		return character.PrimaryPart
	end
	return character:FindFirstChildWhichIsA("BasePart")
end

local function canFireNow(): boolean
	local now = os.clock()
	if now - lastAt < COOLDOWN_SEC then
		return false
	end
	lastAt = now
	return true
end

janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessedEvent: boolean)
	--- Dev hotkeys: do not tie to `gameProcessedEvent` (chat / layered GUI often eats Z/X/C with no TextBox focus).
	if UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		local on = CritWiggleDebugTrace.toggle()
		local label = on and "ON" or "OFF"
		print(
			("[DamageNumberKeysMocktest] === Crit wiggle trace: %s ===  channel=%s | Workspace.%s = \"%s\""):format(
				label,
				CritWiggleDebugTrace.TRACE_CHANNEL,
				DebugTraceGate.ATTRIBUTE_NAME,
				DebugTraceGate.getCsv()
			)
		)
		return
	end
	if not canFireNow() then
		return
	end
	local host = getLocalHost()
	if not host then
		if not warnedNoHost then
			warnedNoHost = true
			warn("[DamageNumberKeysMocktest] No character / HumanoidRootPart yet — wait for spawn, then try Z/X/C.")
		end
		return
	end
	warnedNoHost = false
	if input.KeyCode == Enum.KeyCode.Z then
		SpawnNumberService.spawnDetachedAtCFrame(host.CFrame, rng:NextInteger(28, 95), {
			context = "player",
			slotX = 0,
		})
	elseif input.KeyCode == Enum.KeyCode.X then
		SpawnNumberService.spawnDetachedAtCFrame(host.CFrame, rng:NextInteger(110, 420), {
			context = "player",
			slotX = 0,
			meta = { isCritical = true },
		})
	elseif input.KeyCode == Enum.KeyCode.C then
		DamageNumbers.spawn(host, rng:NextInteger(6, 48), "CoinValue", {
			BaseOffsetX = 0,
		})
	end
end), "Disconnect")

print("[DamageNumberKeysMocktest] loaded — Z=Damage, X=Critical, C=Coin | V=toggle crit trace (see Client Output)")
