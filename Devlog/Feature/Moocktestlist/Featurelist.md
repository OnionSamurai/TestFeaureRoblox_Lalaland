---
title: "Mocktest feature list"
date: 2026-05-05
feature_area: mocktest
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/mocktest
packages: []
related:
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
# Mocktest feature list

Short index of active mocktests. Update this file when mocktests are added, modified, removed, or converted.

| Name                                  | Notes                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Battle-radius marker spawn            | **Wiring:** `src/client_mocktest/BattleRadiusSpawnMocktest.client.luau`, `src/server_mocktest/BattleRadiusSpawnMocktest.luau`, `MocktestEntry`. **Shared block:** `src/shared/Mocktest/MocktestBattleRadiusMarkers.luau` — remote `BattleRadiusSpawnMocktest`, tag **`battleradius`**, attr **`MocktestBattleRadius`** (prod place **omits** `server_mocktest`; proximity battle **skips** these)                                                   |
| Summon + ally-tag hover highlight     | `src/client_mocktest/SummonHighlightHoverMocktest.client.luau` — **H**; pierce ray → first **`summon`** (ghost if any) or **`ally`** → one green `Highlight`; NOTE: Transparency vs Highlight in file header                                                                                                                                                                                                                                        |
| Summon switch input                   | **Converted to main feature:** `src/client/bootstrap/SummonSwitchInput.luau` (started by `src/client/Main.client.luau`) — **F** / **1–3** via `BattleSwitchSummon` — battle uses bench/entity routing + cooldown guard, OOB uses summon def ids                                                                                                                                                                                                     |
| Summon switch debug listener (client) | `src/client_mocktest/SummonSwitchDebugClientMocktest.client.luau` — listens to `BattleDebugEvent` and logs only `summon_switch_applied` / `summon_switch_rejected` via central `DebugLog` (`scope: SummonSwitchDebugClient`); gated by `Mocktest_SummonSwitchDebugClient`                                                                                                                                                                           |
| Damage number key preview (client)    | `src/client_mocktest/DamageNumberKeysMocktest.client.luau` — **Z** normal damage, **X** critical damage, **C** coin value on local character; gated by `Mocktest_DamageNumberKeys`. **Requires `default.project.json`** (or any Rojo tree that includes `StarterPlayerScripts.Mocktest`); **`production.project.json` omits client mocktests** so the script never loads. Hotkeys skip `gameProcessedEvent` but not a focused **TextBox** (typing). |
| Summon mock pickup (`mocksummon`)     | **`src/server_mocktest/MockSummonPickupMocktest.luau`** (+ `MocktestEntry`), **`src/shared/Mocktest/MockSummonPartKeys.luau`** — tag **`mocksummon`**; attribute **`Summon` = `A`/`B`/`C` or `1`/`2`/`3`** → **`summon_starter_fox` / `summon_ice_sprite` / `summon_stone_wisp`**; legacy truthy **`SummonA`/`B`/`C`** still OK; **`ProximityPrompt`** `SummonPickupPrompt` + **`Triggered`**; gated by **`Mocktest_SummonMockPickup`**             |
| Active summon KO + auto-promote (K)   | **`src/client_mocktest/MockKillActiveSummonSwitchMocktest.client.luau`**, **`src/server_mocktest/MockKillActiveSummonSwitchMocktest.luau`** (+ `MocktestEntry`) — remote **`MocktestKillActiveSummonSwitch`**; **K** in battle sets active summon HP to 0 and runs **`recoverActiveSummonIfDeadAfterDamage`** (real death-promote + profile mirror); gated by **`Mocktest_ActiveSummonKillSwitch`** |
| Ally summon ray pick (production)     | `src/client/ui/CardHand/AllyTaggedSummonPickClient.luau` + `SummonVisualSmoother` (`ally` tag on local smooth display); server via `TargetResolver` + `summonEntityId` in payload                                                                                                                                                                                                                                                                   |
| VFXset emit command (Studio mocktest) | `src/server_mocktest/VfxOrchestratorCommands.luau` — Command Bar helper `emitSelectedVfxSet()`; selects ancestors tagged **`VFXset`** and triggers `TaggedVfxOrchestrator.play` via temporary tag (runtime-equivalent emit path); not included in `production.project.json`                                                                                                                                                                         |
| Mocktest policy                       | `src/shared/config/MocktestPolicy.luau` — `enabled()` (place + Studio); **`featureEnabled(key)`** via Workspace `Mocktest_<key>` (`SummonSwitchDebugClient`, `SummonHighlightHover`, `BattleRadiusSpawn`, `DamageNumberKeys`, `SummonMockPickup`, `ActiveSummonKillSwitch`)                                                                                                                                                                          |

**Production:** battleradius proximity → battle session: `src/shared/config/BattleradiusProximityBattleConfig.luau`, `src/server/Battle/BattleradiusProximityBattleStarter.luau`, remotes `BattleradiusProximityRaceResult` / `BattleradiusProximityWinnerBattle`.
