--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerRoot = script.Parent.Parent.Parent:WaitForChild("Server")
local LiveAdminPolicy = require(ServerRoot:WaitForChild("bootstrap"):WaitForChild("LiveAdmin"):WaitForChild("LiveAdminPolicy"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local MocktestRegistry = require(script.Parent:WaitForChild("MocktestRegistry"))

local REQUEST_PANEL_NAME = "DevAdmin_RequestPanel"
local RUN_MOCKTEST_NAME = "DevAdmin_RunMocktest"

local DevAdminMenuNetwork = {}

local function ensureRemoteFunction(name: string): RemoteFunction
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	local rf = Instance.new("RemoteFunction")
	rf.Name = name
	rf.Parent = ReplicatedStorage
	return rf
end

local function mayUseDevMenu(player: Player): boolean
	if not MocktestPolicy.enabled() then
		return false
	end
	-- Kit LiveAdminPolicy API (vendor): canOpenPanel — Studio always true; live uses group rank.
	if LiveAdminPolicy.canOpenPanel(player) then
		return true
	end
	-- Studio play: allow when mocktest is on (local iteration without strict owner match).
	if MocktestPolicy.isStudio() then
		return true
	end
	return false
end

local function onRequestPanel(player: Player): { [string]: any }
	if not mayUseDevMenu(player) then
		return { open = false }
	end
	local clientEntries = {
		{
			key = "CardHandUiPreview",
			label = "CardHand UI + HP bar",
			description = "Toggle isolated HandApp preview (hand, battle HUD, HP bars).",
			policyKey = MocktestPolicy.Features.CardHandUiPreview,
			side = "client",
			category = "ui",
		},
		{
			key = "VfxCloudHarness",
			label = "Cloud VFX harness",
			description = "Panel: preload/reload Heal cloud bundles, play at character.",
			policyKey = MocktestPolicy.Features.VfxCloudHarness,
			side = "client",
			category = "vfx",
		},
		{
			key = "BattleModeHarness",
			label = "Battle mode harness",
			description = "Use E on battleradius / battleE prompts (always on when enabled).",
			policyKey = MocktestPolicy.Features.BattleModeHarness,
			side = "info",
			category = "battle",
		},
		{
			key = "DamageNumberKeys",
			label = "Damage number keys",
			description = "Press Z/X/C for damage viz; V toggles crit trace.",
			policyKey = MocktestPolicy.Features.DamageNumberKeys,
			side = "info",
			category = "battle",
		},
	}
	local outClient = {}
	for _, row in clientEntries do
		if MocktestPolicy.featureEnabled(row.policyKey) then
			table.insert(outClient, row)
		end
	end
	return {
		open = true,
		mode = "mocktest",
		serverEntries = MocktestRegistry.listEnabled(),
		clientEntries = outClient,
	}
end

local function onRunMocktest(player: Player, key: any): { [string]: any }
	if not mayUseDevMenu(player) then
		return { ok = false, code = "FORBIDDEN" }
	end
	if type(key) ~= "string" then
		return { ok = false, code = "BAD_KEY" }
	end
	return MocktestRegistry.run(player, key)
end

function DevAdminMenuNetwork.start()
	local requestPanel = ensureRemoteFunction(REQUEST_PANEL_NAME)
	local runMocktest = ensureRemoteFunction(RUN_MOCKTEST_NAME)

	requestPanel.OnServerInvoke = function(player: Player)
		local ok, result = pcall(onRequestPanel, player)
		if not ok then
			warn(("[DevAdminMenuNetwork] onRequestPanel failed: %s"):format(tostring(result)))
			return { open = false, code = "SERVER_ERROR" }
		end
		return result
	end

	runMocktest.OnServerInvoke = function(player: Player, key: any)
		local ok, result = pcall(onRunMocktest, player, key)
		if not ok then
			warn(("[DevAdminMenuNetwork] onRunMocktest failed: %s"):format(tostring(result)))
			return { ok = false, code = "SERVER_ERROR" }
		end
		return result
	end
end

return DevAdminMenuNetwork
