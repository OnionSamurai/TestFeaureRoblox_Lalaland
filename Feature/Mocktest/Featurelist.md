# Mocktest feature list

Short index of active mocktests. Update this file when mocktests are added, modified, removed, or converted.

| Name | Notes |
|------|--------|
| Battle-radius marker spawn | **Wiring:** `src/client_mocktest/BattleRadiusSpawnMocktest.client.luau`, `src/server_mocktest/BattleRadiusSpawnMocktest.luau`, `MocktestEntry`. **Shared block:** `src/shared/Mocktest/MocktestBattleRadiusMarkers.luau` — remote `BattleRadiusSpawnMocktest`, tag **`battleradius`**, attr **`MocktestBattleRadius`** (prod place **omits** `server_mocktest`; proximity battle **skips** these) |
| Summon + ally-tag hover highlight | `src/client_mocktest/SummonHighlightHoverMocktest.client.luau` — **H**; pierce ray → first **`summon`** (ghost if any) or **`ally`** → one green `Highlight`; NOTE: Transparency vs Highlight in file header |
| Summon switch input | `src/client_mocktest/SummonSwitchMocktest.client.luau` — **J** / **1–3** via `BattleSwitchSummon` — **battle:** entity id + energy + **~6s switch cooldown** (mocktest skips fire while cooldown); **OOB:** def id → profile `activeSummonId` (**no-op** if profile already that def; server logs reason). OOB **J** cycle starts at roster slot **1** (fox) so first press is not accidentally slot 2 (ice) vs saved profile |
| Ally summon ray pick (production) | `src/client/ui/CardHand/AllyTaggedSummonPickClient.luau` + `SummonVisualSmoother` (`ally` tag on local smooth display); server via `TargetResolver` + `summonEntityId` in payload |
| Mocktest policy | `src/shared/config/MocktestPolicy.luau` — `enabled()` (place + Studio); **`featureEnabled(key)`** via Workspace `Mocktest_<key>` (`SummonSwitch`, `SummonHighlightHover`, `BattleRadiusSpawn`) |

**Production:** battleradius proximity → battle session: `src/shared/config/BattleradiusProximityBattleConfig.luau`, `src/server/Battle/BattleradiusProximityBattleStarter.luau`, remotes `BattleradiusProximityRaceResult` / `BattleradiusProximityWinnerBattle`.
