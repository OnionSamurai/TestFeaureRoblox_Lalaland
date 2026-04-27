# Mocktest feature list

Short index of active mocktests. Update this file when mocktests are added, modified, removed, or converted.

| Name | Notes |
|------|--------|
| Battle-radius marker spawn | `src/client_mocktest/BattleRadiusSpawnMocktest.client.luau`, `src/server_mocktest/BattleRadiusSpawnMocktest.luau`, entry `src/server_mocktest/MocktestEntry.server.luau` — remote `BattleRadiusSpawnMocktest`, tag **`battleradius`**, attr **`MocktestBattleRadius`** (production proximity battle **skips** these) |
| Summon + ally-tag hover highlight | `src/client_mocktest/SummonHighlightHoverMocktest.client.luau` — **H**; pierce ray → first **`summon`** (ghost if any) or **`ally`** → one green `Highlight`; NOTE: Transparency vs Highlight in file header |
| Ally world tag (solo / hand) | `src/client_mocktest/AllyTaggedWorldTargetMocktestClient.luau`, `src/server_mocktest/AllyTaggedWorldTargetMocktestServer.luau` — **not** in `production.project.json` |
| Mocktest policy | `src/shared/config/MocktestPolicy.luau` — required by `*_mocktest` scripts |
| Prod bridges (no mocktest rules) | `src/client/ui/CardHand/OptionalMocktestClientHooks.luau`, `src/server/Battle/Targeting/OptionalMocktestTargetHook.luau` — dynamic `FindFirstChild` + `require` only if Mocktest folders exist |

**Production:** battleradius proximity → battle session: `src/shared/config/BattleradiusProximityBattleConfig.luau`, `src/server/Battle/BattleradiusProximityBattleStarter.luau`, remotes `BattleradiusProximityRaceResult` / `BattleradiusProximityWinnerBattle`.
