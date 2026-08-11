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

Index by **main feature mirror** and **on-disk folder**. Update when mocktests change.

**Structure:** `[[Feature/Moocktestlist/Mocktest-Structure]]` · **READMEs:** `src/client_mocktest/README.md` · `src/server_mocktest/README.md` · `src/shared/Mocktest/README.md`  
**Agent skill:** `@mocktest-feature-mirror`

---

## Bootstrap & policy (root only)

| Name | Path |
|------|------|
| Client mocktest entry | `src/client_mocktest/MocktestEntry.client.luau` |
| Server mocktest entry | `src/server_mocktest/MocktestEntry.server.luau` |
| Mocktest policy | `src/shared/config/MocktestPolicy.luau` |

---

## Admin — dev menu (`client_mocktest/admin/`, `server_mocktest/admin/`)

| Name | Path | Notes |
|------|------|--------|
| Dev menu boot (**G**) | `DevAdminMenuBoot.client.luau` | Opens mocktest registry panel |
| Dev menu UI | `DevAdminMenuApp.luau` | React cards — **Run** dispatches by `side` |
| Client actions | `DevAdminMenuActions.luau` | `run(key)` → mocktest `toggleFromMenu()` / `runFromMenu()` |
| Server network | `server_mocktest/admin/DevAdminMenuNetwork.luau` | `clientEntries` (UI rows) + `DevAdmin_RequestPanel` |
| Server registry | `server_mocktest/admin/MocktestRegistry.luau` | `serverEntries` + `DevAdmin_RunMocktest` |

**Wiring rule:** new/changed mocktest harness → update registry + menu rows in the same PR. `@mocktest-feature-mirror` § Dev menu (G) trigger wiring.

| G menu key | Side | Mocktest module |
|------------|------|-----------------|
| `CardHandUiPreview` | client | `ui/CardHand/CardHandUiPreviewMocktest.luau` |
| `VfxCloudHarness` | client | `vfx/VfxCloudHarnessMocktest.luau` |
| `BattleRadiusSpawn` | server | `server_mocktest/battle/BattleRadiusSpawnMocktest.luau` |
| `BattleModeHarness` | info | `battle/BattleModeHarnessMocktest.client.luau` (E prompts) |
| `DamageNumberKeys` | info | `battle/DamageNumberKeysMocktest.client.luau` (Z/X/C/V) |

**Live admin (F12):** production — see `[[Feature/CoreLog/LiveAdmin]]`.

---

## UI — CardHand (`client_mocktest/ui/CardHand/`)

| Name | Path | Policy |
|------|------|--------|
| CardHand UI preview | `CardHandUiPreviewMocktest.luau` + `CardHandUiPreviewBoot.client.luau` — **L** toggles on/off; debug scope `CardHandUiPreview` / `CardHandUiPreviewBoot` | `CardHandUiPreview` |
| Preview store | `HandSessionPreviewStore.luau` — types alias `HandSessionStore`; parity: `[[Feature/Moocktestlist/Mocktest-Structure#Mirror store parity]]` | (with preview) |

**Mirrors:** `HandApp`, `HandSessionStore`, `bootstrap/CardHand`.

---

## Battle (`client_mocktest/battle/`, `server_mocktest/battle/`, `shared/Mocktest/battle/`)

| Name | Path | Policy |
|------|------|--------|
| Proximity harness | `client_mocktest/battle/BattleModeHarnessMocktest.client.luau` | `BattleModeHarness` |
| Radius spawn (client) | `client_mocktest/battle/BattleRadiusSpawnMocktest.client.luau` | `BattleRadiusSpawn` |
| Radius spawn (server) | `server_mocktest/battle/BattleRadiusSpawnMocktest.luau` | `BattleRadiusSpawn` |
| Radius markers (shared) | `shared/Mocktest/battle/MocktestBattleRadiusMarkers.luau` | — |
| Damage number keys | `client_mocktest/battle/DamageNumberKeysMocktest.client.luau` | `DamageNumberKeys` |
| Active summon KO (client) | `client_mocktest/battle/MockKillActiveSummonSwitchMocktest.client.luau` | `ActiveSummonKillSwitch` |
| Active summon KO (server) | `MockKillActiveSummonSwitchMocktest.luau` + `MockKillActiveSummonSwitchBoot.server.luau` | `ActiveSummonKillSwitch` |

**Prod battle entry:** `BattleradiusProximityBattleConfig`, `BattleradiusProximityBattleStarter`.

---

## Summon (`client_mocktest/summon/`, `server_mocktest/summon/`, `shared/Mocktest/summon/`)

| Name | Path | Policy |
|------|------|--------|
| Switch input | **Promoted:** `src/client/bootstrap/SummonSwitchInput.luau` | — |
| Switch debug logs | `client_mocktest/summon/SummonSwitchDebugClientMocktest.client.luau` | `SummonSwitchDebugClient` |
| Mock pickup (server) | `MockSummonPickupMocktest.luau` + `MockSummonPickupBoot.server.luau` | `SummonMockPickup` |
| Pickup keys (shared) | `shared/Mocktest/summon/MockSummonPartKeys.luau` | — |
| Hover highlight | `client_mocktest/summon/SummonHighlightHoverMocktest.client.luau` | `SummonHighlightHover` |
| Ally ray pick | **Prod seam:** `AllyTaggedSummonPickClient` + `SummonVisualSmoother` | — |

---

## VFX (`client_mocktest/vfx/`, `server_mocktest/vfx/`)

| Name | Path | Policy |
|------|------|--------|
| Cloud VFX harness | `client_mocktest/vfx/VfxCloudHarnessMocktest.luau` + `VfxCloudHarnessApp.luau` — **G → VFX tab → Run** opens panel; play/reload Heal (`preferResolvedTarget=false`, follow HRP; stage knobs only — color opt-in via `colorProfileId` / `tiltOverlayProfileId`). Debug: `[VfxSpawn]`. Playbook: [[Feature/CoreLog/Heal-Cloud-VFX-Playbook]] · style: [[Kit/Feature/VFX/Feature-FX-Reuse-Split]] | `VfxCloudHarness` |
| VFXset emit command | `server_mocktest/vfx/VfxOrchestratorCommands.luau` | — |

**Mirrors:** `TaggedVfxOrchestrator`, `VfxBundleLoadService`, `VfxCloudBundleRegistry`. Command Bar: `require(game.ServerScriptService.Mocktest.vfx.VfxOrchestratorCommands)`.

---

## Profile / mock data (not `*_mocktest`)

| Name | Path |
|------|------|
| Mock profile scenarios | `src/server/config/MockProfile/` |
