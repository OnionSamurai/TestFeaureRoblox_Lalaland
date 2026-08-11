--!strict
--[[
	Dev Admin Menu (G) — panel payload + server Run dispatch.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local MocktestRegistry = require(script.Parent:WaitForChild("MocktestRegistry"))

local DevAdminMenuNetwork = {}

local CLIENT_ENTRIES = {
	{
		key = "TestVfxClick",
		label = "Click tagged testVFX",
		description = "Always on in Play: click objects tagged testVFX to spawn TrailSpiral locally.",
		category = "vfx",
		side = "info",
		policyKey = "",
	},
}

local function canOpenPanel(_player: Player): boolean
	return MocktestPolicy.enabled()
end

function DevAdminMenuNetwork.onRequestPanel(player: Player): { ok: boolean, code: string?, serverEntries: any?, clientEntries: any? }
	if not canOpenPanel(player) then
		return { ok = false, code = "not_allowed" }
	end

	local serverEntries = table.create(#MocktestRegistry.ENTRIES)
	for _, row in MocktestRegistry.ENTRIES do
		table.insert(serverEntries, {
			key = row.key,
			label = row.label,
			description = row.description,
			category = row.category,
			side = "server",
			policyKey = row.policyKey,
			enabled = MocktestPolicy.featureEnabled(row.policyKey),
		})
	end

	local clientEntries = table.create(#CLIENT_ENTRIES)
	for _, row in CLIENT_ENTRIES do
		table.insert(clientEntries, {
			key = row.key,
			label = row.label,
			description = row.description,
			category = row.category,
			side = row.side,
			policyKey = row.policyKey,
			enabled = true,
		})
	end

	return {
		ok = true,
		serverEntries = serverEntries,
		clientEntries = clientEntries,
		studio = RunService:IsStudio(),
	}
end

function DevAdminMenuNetwork.onRunServerMocktest(player: Player, key: string): { ok: boolean, code: string? }
	if not canOpenPanel(player) then
		return { ok = false, code = "not_allowed" }
	end
	return MocktestRegistry.run(player, key)
end

local started = false

function DevAdminMenuNetwork.start()
	if started then
		return
	end
	started = true

	if not MocktestPolicy.enabled() then
		return
	end

	local req = ReplicatedStorage:WaitForChild("DevAdmin_RequestPanel") :: RemoteFunction
	req.OnServerInvoke = function(player: Player)
		return DevAdminMenuNetwork.onRequestPanel(player)
	end

	local runFn = ReplicatedStorage:WaitForChild("DevAdmin_RunServerMocktest") :: RemoteFunction
	runFn.OnServerInvoke = function(player: Player, key: any)
		if typeof(key) ~= "string" then
			return { ok = false, code = "bad_key" }
		end
		return DevAdminMenuNetwork.onRunServerMocktest(player, key)
	end
end

return DevAdminMenuNetwork
