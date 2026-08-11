---
title: "Mocktest inventory"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/mocktest
  - game/battle
packages:
  - janitor
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
  - "[[Tooling/package-docs/janitor]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Mock scripts (**`janitor`**).

Index: **`[[Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Tooling/package-docs/janitor]] · index: [[Tooling/package-docs/PACKAGES_OVERVIEW]]
# Mocktest inventory

Reference list of **mocktest inputs**, **environment policy**, and **supporting code paths**.

> [!tip] Current script paths
> Mocktests now live in **category subfolders** (`ui/CardHand/`, `battle/`, `summon/`, `vfx/`). For layout and conventions, use **`[[Feature/Moocktestlist/Mocktest-Structure]]`**; for script paths, **`[[Feature/Moocktestlist/Featurelist]]`**. This note keeps policy and wiring detail.

Last updated: **2026-06-10** (category folder layout; CardHand preview mirror-store parity — see `[[Feature/Moocktestlist/Mocktest-Structure#Mirror store parity]]`; ally-tag isolated — see [Card-Summon-Battle-Core.md §2.6](Card-Summon-Battle-Core.md)).

To refresh: `Devlog/Feature/Moocktestlist/Featurelist.md` · grep `mocktest`, `Mocktest`, `BattleRadiusSpawnMocktest`.

---

## Environment policy (`MocktestPolicy`)

| Item | Path |
|------|------|
| Shared gate | `src/shared/config/MocktestPolicy.luau` |

**Rules**

- **`ALLOWED_PLACE_IDS`**: Roblox place ids where mocktest is **on** for published sessions. Current dev place: **`74451223904199`**.
- **`ALLOW_IN_STUDIO`**: When `true`, `RunService:IsStudio()` also enables mocktest (local iteration without depending on place id). Set to **`false`** if you must disable mocktest even in Studio (e.g. when auditing a production place file locally).

**Wired callers**

- `src/server_mocktest/battle/BattleRadiusSpawnMocktest.luau` — ignores `BattleRadiusSpawnMocktest` remote when disabled (only synced in dev Rojo profile).
- `src/client_mocktest/battle/BattleRadiusSpawnMocktest.client.luau` — script exits immediately when disabled (no `G` listener).

**Production live place**

- Do **not** add the live player-facing place id to `ALLOWED_PLACE_IDS`.
- If live and dev share one place id, mocktest cannot be separated by place id alone; use a separate staging place or set `ALLOW_IN_STUDIO = false` and rely on other controls.

---

## Rojo: dev vs prod trees

| File | Role |
|------|------|
| `default.project.json` | **Dev / default sync**: maps `ServerScriptService.Mocktest` → `src/server_mocktest`, `StarterPlayerScripts.Mocktest` → `src/client_mocktest`. |
| `production.project.json` | **Prod sync**: same tree as default **except** no `Mocktest` folders — **all** `src/*_mocktest` scripts are omitted from the place. |

**Commands**

- Dev: `rojo serve` (uses `default.project.json`) or `rojo serve default.project.json`
- Prod build: `rojo serve production.project.json` / `rojo build production.project.json -o Place.rbxlx` (adjust flags to your pipeline)

**Folders (`*_mocktest`)**

- `src/client_mocktest/` — `ui/CardHand/`, `battle/`, `summon/` (self-boot `*.client.luau` + `*Boot.client.luau`).
- `src/server_mocktest/` — `battle/`, `summon/`, `vfx/` (`MocktestEntry.server.luau` + `*Boot.server.luau` where needed).
- `src/shared/Mocktest/` — `battle/`, `summon/` reusable blocks.

**Production main tree (no mocktest payload fields)**

- Shared targeting (`ClientTargetSystem`, `TargetPayloadSchema`, `TargetResolver`) handles ally/enemy/self/free; ally summon mesh picks use **`AllyTaggedSummonPickClient`** + **`SummonVisualSmoother`** (`ally` tag on local smooth display). No mocktest bridge on `BattleSession`.

**Remote**

- `src/server/Remotes/init.luau` still ensures `BattleRadiusSpawnMocktest`, `BattleradiusProximityRaceResult`, and `BattleradiusProximityWinnerBattle` for both profiles (harmless in prod if unused). Remove from `Remotes` later if you want zero prod surface.

---

## Standalone temporary scripts

| Item | Path | Behavior |
|------|------|----------|
| Client input | `src/client_mocktest/battle/BattleRadiusSpawnMocktest.client.luau` | **Key `G`** (skipped if `gameProcessedEvent`) fires `ReplicatedStorage.BattleRadiusSpawnMocktest`. Cooldown **0.35s**. Janitor on `InputBegan`. |
| Server utility | `src/server_mocktest/battle/BattleRadiusSpawnMocktest.luau` | On `BattleRadiusSpawnMocktest`: clears that player’s prior markers; spawns **6** neon cylinders in a **radius 14** ring at HRP; parent `Workspace.MocktestBattleRadiusMarkers`; **CollectionService** tag **`battleradius`**; attributes `ZoneId` (`zone_forest_1`), `MocktestBattleRadius`, `MocktestOwnerUserId`. Cleanup on `PlayerRemoving`. |

### Wiring (battle-radius mocktest)

- `src/server/Remotes/init.luau` — `ensureRemote("BattleRadiusSpawnMocktest", "RemoteEvent")`
- `src/server_mocktest/MocktestEntry.server.luau` — `BattleRadiusSpawnMocktest.start()` when enabled (dev Rojo only)
- `src/server_mocktest/battle/MockKillActiveSummonSwitchBoot.server.luau` — self-boot kill-switch (dev Rojo only)
- `src/client_mocktest/battle/BattleModeHarnessMocktest.client.luau` — replaces former `src/client/BattleModeTest.client.luau` (removed from prod tree)

---

## Ally summon targeting (production — not mocktest)

CollectionService tag **`ally`** on the **local player's** smooth summon clone (`SummonVisualSmoother`). **`AllyTaggedSummonPickClient`** ray-picks after `ClientTargetSystem`; **`HandApp`** sends `summonEntityId` + `allyWorldCenter`; **`TargetResolver`** resolves heal server-side.

| Piece | Path |
|-------|------|
| Client pick | `src/client/ui/CardHand/AllyTaggedSummonPickClient.luau` |
| Smooth visual + tag | `src/client/bootstrap/SummonVisualSmoother.luau` |
| Hand wiring | `src/client/ui/CardHand/HandApp.luau` |
| Server | `src/server/Battle/Targeting/TargetResolver.luau` |

### Doc vs code (tag name)

- Older devlog prose may say **`allies`**; **runtime** uses tag **`ally`** on summon mesh picks.

---

## Cursor workflow (not Roblox)

- `.cursor/rules/mocktest-temporary-workflow.mdc` — when the user says **mocktest**, treat as temporary prototype first; promote to production only on explicit request.

---

## Quick grep checklist

```text
mocktest
Mocktest
BattleRadiusSpawnMocktest
AllyTaggedSummonPickClient
```
