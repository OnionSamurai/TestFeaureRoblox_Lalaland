--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

export type RegistryEntry = {
	key: string,
	label: string,
	description: string,
	policyKey: string,
}

local ENTRIES: { RegistryEntry } = {
	{
		key = "BattleRadiusSpawn",
		label = "Battle radius markers",
		description = "Spawn battleradius ring markers around you.",
		policyKey = MocktestPolicy.Features.BattleRadiusSpawn,
	},
}

local MocktestRegistry = {}

function MocktestRegistry.listEnabled(): { RegistryEntry }
	local out: { RegistryEntry } = {}
	for _, entry in ENTRIES do
		if MocktestPolicy.featureEnabled(entry.policyKey) then
			table.insert(out, entry)
		end
	end
	return out
end

function MocktestRegistry.run(player: Player, key: string): { ok: boolean, code: string? }
	if key == "BattleRadiusSpawn" then
		if not MocktestPolicy.featureEnabled(MocktestPolicy.Features.BattleRadiusSpawn) then
			return { ok = false, code = "FEATURE_OFF" }
		end
		local battleFolder = script.Parent.Parent:WaitForChild("battle")
		local spawnMod = require(battleFolder:WaitForChild("BattleRadiusSpawnMocktest"))
		if type(spawnMod.spawnForPlayer) == "function" then
			spawnMod.spawnForPlayer(player)
			return { ok = true }
		end
		return { ok = false, code = "SPAWN_UNAVAILABLE" }
	end

	return { ok = false, code = "UNKNOWN_KEY" }
end

return MocktestRegistry
