--[[
	Starts mocktest-only server systems. Present only when syncing with default.project.json
	(not production.project.json). Remotes are created by Server/Main (Remotes init).

	Ally-tag summon targeting is **production**: `AllyTaggedSummonPickClient` + `SummonVisualSmoother` (`ally` tag).

	Per-feature off: `Workspace.Mocktest_BattleRadiusSpawn = false` (see `MocktestPolicy`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

if not MocktestPolicy.enabled() then
	return
end

local function safeRequire(label: string, moduleScript: ModuleScript): any?
	local ok, mod = pcall(require, moduleScript)
	if not ok then
		warn(("[MocktestEntry.server] require %s failed: %s"):format(label, tostring(mod)))
		return nil
	end
	return mod
end

local DevAdminMenuNetwork = safeRequire(
	"DevAdminMenuNetwork",
	script.Parent:WaitForChild("admin"):WaitForChild("DevAdminMenuNetwork") :: ModuleScript
)
if DevAdminMenuNetwork and type(DevAdminMenuNetwork.start) == "function" then
	DevAdminMenuNetwork.start()
end

local BattleRadiusSpawnMocktest = safeRequire(
	"BattleRadiusSpawnMocktest",
	script.Parent:WaitForChild("battle"):WaitForChild("BattleRadiusSpawnMocktest") :: ModuleScript
)
-- ActiveSummonKillSwitch self-boots via `battle/MockKillActiveSummonSwitchBoot.server.luau`.

local function safeStart(label: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(("[MocktestEntry.server] %s failed to start: %s"):format(label, tostring(err)))
	end
end

if MocktestPolicy.featureEnabled(MocktestPolicy.Features.BattleRadiusSpawn) then
	if BattleRadiusSpawnMocktest then
		safeStart("BattleRadiusSpawn", function()
			BattleRadiusSpawnMocktest.start()
		end)
	end
else
	print("[MocktestEntry.server] BattleRadiusSpawn OFF — Workspace Mocktest_BattleRadiusSpawn = false")
end

-- Summon pickup self-boots via `summon/MockSummonPickupBoot.server.luau`.
-- ActiveSummonKillSwitch self-boots via `battle/MockKillActiveSummonSwitchBoot.server.luau`.
