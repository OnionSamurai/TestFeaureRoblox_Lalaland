# Server mocktest (`src/server_mocktest/`)

Dev-only server wiring — **omitted** from `production.project.json`. Folders mirror main feature areas.

```
server_mocktest/
  MocktestEntry.server.luau    ← bootstrap (root only)
  battle/                      ← mirrors battle zones, summon KO loop
  summon/                      ← mirrors roster / world pickup
  vfx/                         ← mirrors TaggedVfxOrchestrator (Studio helpers)
```

| Folder | Mirrors (production) | Scripts |
|--------|----------------------|---------|
| `battle/` | `BattleradiusProximityBattleStarter`, summon death promote | `BattleRadiusSpawnMocktest`, `MockKillActiveSummonSwitchMocktest` + `MockKillActiveSummonSwitchBoot.server.luau` |
| `summon/` | Profile grant / roster | `MockSummonPickupMocktest` + `MockSummonPickupBoot.server.luau` |
| `vfx/` | `shared/vfx/` orchestrator | `VfxOrchestratorCommands` |

Shared building blocks live under `src/shared/Mocktest/<category>/` (not here).

**Rojo naming:** boot scripts use `*Boot.server.luau` — never the same base name as the `.luau` module.

**Agent:** `@mocktest-feature-mirror` · **Index:** `Devlog/Feature/Moocktestlist/Featurelist.md`
