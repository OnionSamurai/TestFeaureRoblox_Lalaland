--!strict
--[[
	Server dispatch table for **G → Dev Admin Menu → Run** (server-side mocktests).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

export type RegistryEntry = {
	key: string,
	label: string,
	description: string,
	category: string,
	policyKey: string,
}

local PlayVfxDemoMocktest = require(script.Parent.Parent:WaitForChild("vfx"):WaitForChild("PlayVfxDemoMocktest"))

local ENTRIES: { RegistryEntry } = {
	{
		key = "PlayVfxDemo",
		label = "Play VFX (local)",
		description = "Fires PlayVfx localClient — only you see the heal VFXset.",
		category = "vfx",
		policyKey = MocktestPolicy.Features.PlayVfxDemo,
	},
	{
		key = "PlayVfxDemoBroadcast",
		label = "Play VFX (broadcast)",
		description = "Fires PlayVfx broadcast — all clients see the heal VFXset (flex).",
		category = "vfx",
		policyKey = MocktestPolicy.Features.PlayVfxDemo,
	},
}

local MocktestRegistry = {
	ENTRIES = ENTRIES,
}

function MocktestRegistry.run(player: Player, key: string): { ok: boolean, code: string? }
	if key == "PlayVfxDemo" then
		if not MocktestPolicy.featureEnabled(MocktestPolicy.Features.PlayVfxDemo) then
			return { ok = false, code = "policy_off" }
		end
		return PlayVfxDemoMocktest.runLocalClient(player)
	end
	if key == "PlayVfxDemoBroadcast" then
		if not MocktestPolicy.featureEnabled(MocktestPolicy.Features.PlayVfxDemo) then
			return { ok = false, code = "policy_off" }
		end
		return PlayVfxDemoMocktest.runBroadcast(player)
	end
	return { ok = false, code = "unknown_key" }
end

return MocktestRegistry
