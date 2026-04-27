--[[
	Starts mocktest-only server systems. Present only when syncing with default.project.json
	(not production.project.json). Remotes are created by Server/Main (Remotes init).

	Ally world-tag mocktest (`AllyTaggedWorldTargetMocktestServer`) is loaded lazily from
	`BattleSession` via `OptionalMocktestTargetHook` — no start() here.
]]

local BattleRadiusSpawnMocktest = require(script.Parent:WaitForChild("BattleRadiusSpawnMocktest"))

BattleRadiusSpawnMocktest.start()
