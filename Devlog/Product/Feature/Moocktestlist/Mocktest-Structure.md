---
title: "Mocktest structure"
date: 2026-06-10
feature_area: mocktest
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/mocktest
  - devlog/architecture
packages: []
related:
  - "[[Feature/Moocktestlist/Featurelist]]"
  - "[[Feature/Architecture/Server-Namespace-Hierarchy]]"
  - "[[Feature/README]]"
---

# Mocktest structure

Canonical map of the **dev mocktest layer** — repo folders, Studio sync, category mirrors, and conventions. Not the full production tree (see `@repo-folder-map` and `[[Feature/Architecture/Server-Namespace-Hierarchy]]`).

**Agent:** `@mocktest-feature-mirror` · **Script index:** `[[Feature/Moocktestlist/Featurelist]]`

---

## Rojo: dev vs prod

| File | Mocktest in Studio? |
|------|---------------------|
| `default.project.json` | **Yes** — `ServerScriptService.Mocktest`, `StarterPlayerScripts.Mocktest` |
| `production.project.json` | **No** — mocktest folders omitted |

```bash
rojo serve default.project.json
rojo build production.project.json -o Place.rbxlx
```

---

## Three layers

| Layer | Repo | Studio (dev Rojo) | Ships prod? |
|-------|------|-------------------|-------------|
| **Shared blocks** | `src/shared/Mocktest/` | `ReplicatedStorage.Shared.Mocktest` | Yes (inert if never required) |
| **Client wiring** | `src/client_mocktest/` | `StarterPlayerScripts.Mocktest` | **No** |
| **Server wiring** | `src/server_mocktest/` | `ServerScriptService.Mocktest` | **No** |
| **Policy** | `src/shared/config/MocktestPolicy.luau` | via `Shared` | Yes (`enabled()` false on live) |

**Mock profile data** (`src/server/config/MockProfile/`) is separate — not under `*_mocktest`.

---

## Folder tree (category mirrors)

Folders mirror **main feature areas** — not a parallel game architecture.

```text
client_mocktest/
  MocktestEntry.client.luau       # optional autostart only (root)
  ui/CardHand/                    # HandApp preview harness
  battle/                         # harness, radius spawn, damage keys, KO loop
  summon/                         # switch debug, highlight hover

server_mocktest/
  MocktestEntry.server.luau       # lazy/safe starts (root)
  battle/                         # radius spawn, kill-switch
  summon/                         # mock pickup
  vfx/                            # orchestrator Command Bar helpers

shared/Mocktest/
  battle/                         # pillar geometry, tags
  summon/                         # pickup part keys
```

| Category | `client_mocktest/` | `server_mocktest/` | `shared/Mocktest/` |
|----------|-------------------|--------------------|--------------------|
| UI — CardHand | `ui/CardHand/` | — | — |
| Battle | `battle/` | `battle/` | `battle/` |
| Summon | `summon/` | `summon/` | `summon/` |
| VFX | — | `vfx/` | — |
| **Admin menu (G)** | `admin/` | `admin/` | — |

**Per-folder script lists:** `src/client_mocktest/README.md`, `src/server_mocktest/README.md`, `src/shared/Mocktest/README.md`.

---

## Conventions

| Rule | Detail |
|------|--------|
| **Layers** | Blocks → `shared/Mocktest/<category>/`; remotes, keys, policy → `*_mocktest/<category>/` |
| **Prod decoupling** | `src/client/` and `src/server/` must **not** `require` mocktest modules |
| **Boot naming** | `FeatureMocktest.luau` (module) + `FeatureMocktestBoot.client.luau` / `.server.luau` — **never** same base name (Rojo collision breaks `require`) |
| **Self-boot** | Most `*.client.luau` / `*Boot.server.luau` under category folders start when `MocktestPolicy` allows |
| **Gates** | `MocktestPolicy.enabled()` + `featureEnabled(key)` + optional `Workspace.Mocktest_<Key>` |
| **Dev menu (G)** | `client_mocktest/admin/` — unified panel (**G**); **every mocktest with a trigger must register here** — server → `MocktestRegistry.luau`; client runnable → `DevAdminMenuNetwork` + `DevAdminMenuActions` + `toggleFromMenu()`; hotkey-only → `side = "info"`. Checklist: `@mocktest-feature-mirror` § Dev menu (G) trigger wiring |
| **Live admin (`]`)** | Production only — `[[Feature/CoreLog/LiveAdmin]]` |
| **Preview store** | Alias `HandSessionStore` types; `getBattleView()` must satisfy full `BattleView` — see § Mirror store parity |
| **Prod seams** | Ally summon ray pick: `AllyTaggedSummonPickClient` + `SummonVisualSmoother` (not mocktest) |

---

## Prod decoupling (audit)

**Rule:** `src/client/` and `src/server/` must **not** `require` `*_mocktest` or `Shared.Mocktest/*`. Mocktest **may** `require` prod (`HandApp`, `CardHand`, `HandSessionStore`, …).

### Verified (2026-06)

| Check | Result |
|-------|--------|
| `require` of `Mocktest` / `client_mocktest` / `server_mocktest` from `src/client` | **None** |
| `require` of `Mocktest` from `src/server` | **None** |
| Mocktest wiring under `client_mocktest/`, `server_mocktest/`, `shared/Mocktest/<category>/` | **Yes** |
| `production.project.json` omits `Mocktest` Studio folders | **Yes** |

### Removed from prod tree (working tree — commit when ready)

These shipped in prod before the mocktest split; **deleted on disk**, still show as `D` in git until committed:

| Old prod path | Replaced by |
|---------------|-------------|
| `src/client/BattleModeTest.client.luau` | `client_mocktest/battle/BattleModeHarnessMocktest.client.luau` |
| `src/client/bootstrap/CardHandPreview.luau` | `client_mocktest/ui/CardHand/CardHandUiPreviewMocktest.luau` + `CardHandUiPreviewBoot.client.luau` |
| `src/client/ui/CardHand/HandSessionPreviewStore.luau` | `client_mocktest/ui/CardHand/HandSessionPreviewStore.luau` |

### Intentional prod seams (stay in prod — not mocktest)

| Piece | Why |
|-------|-----|
| `SessionStoreContext.luau` | Default `HandSessionStore`; preview injects `Provider` from mocktest only |
| `AllyTaggedSummonPickClient.luau` + `SummonVisualSmoother` | Promoted summon mesh pick (`ally` tag) |
| `BattleradiusProximityBattleStarter` + `BattleradiusProximityBattleConfig` | Skip `MocktestBattleRadius` pillars (G-spawn mock flow) |
| `Remotes/init.luau` | Creates `BattleRadiusSpawnMocktest`, `MocktestKillActiveSummonSwitch` — harmless if unused in prod |

### Synced in prod Rojo but inert when gated

| Path | Note |
|------|------|
| `shared/config/MocktestPolicy.luau` | `enabled()` false on live places |
| `shared/Mocktest/**` | Never required from prod `Client` / `Server` |
| `server/config/MockProfile/` | Studio + `UseMockDataService` only |
| `shared/Debug/CritWiggleDebugTrace.luau` | **V** key helper; used by `DamageNumberKeysMocktest` mocktest |

### Refresh grep

```bash
rg "require.*Mocktest" src/client src/server --glob "*.luau"
rg "HandSessionPreviewStore|CardHandPreview|BattleModeTest" src/client --glob "*.luau"
```

---

## Mirror store parity

When a mocktest **feeds production UI** with in-memory state, the fake store must stay aligned with the real store type. This is **schema drift** — common when prod evolves and the mock copy is hand-maintained.

### Case study: CardHand UI preview (2026-06)

| What looked wrong | What was actually wrong |
|-------------------|-------------------------|
| Press **L** → nothing on screen | Toggle and mount worked (`previewStarted`, `CardHandPreview` in PlayerGui) |
| Boot / input broken | `HandApp` React crash: `#battle.summons` when `summons` was **nil** on preview store |
| Missing guideline only | Duplicate `export type BattleView` + `:: any` injection — Luau did not catch missing fields |

**Fix:** add summon/roster fields to `HandSessionPreviewStore`; **prefer** `export type BattleView = HandSessionStore.BattleView` so future prod fields surface at compile time.

### Prevention checklist

1. **Alias prod types** in mirror store (mocktest may `require` prod; prod must not `require` mocktest).
2. When editing `HandSessionStore` or `HandApp` `battle.*` reads → update `HandSessionPreviewStore` / `defaultPreviewBattleView()`.
3. List fields: `rg "battle\.\w+" src/client/ui/CardHand/HandApp.luau` — each must be non-nil if used with `#`.
4. Smoke: toggle preview; no React error from `HandApp` after `previewStarted`.
5. Agent: `@mocktest-feature-mirror` § **Mirror store parity**; dev review: `@code-review` grep table.

### Known mirror pair

| Production | Mocktest mirror |
|------------|-----------------|
| `HandSessionStore` | `HandSessionPreviewStore` |
| `HandApp` (consumer) | `CardHandUiPreviewMocktest` (injects store via context) |

---

## Related docs

| Doc | Role |
|-----|------|
| `[[Feature/Moocktestlist/Featurelist]]` | Flat script inventory by category |
| `[[Feature/CoreLog/Mocktest-Inventory]]` | Policy, remotes, legacy wiring notes |
| `.cursor/rules/mocktest-temporary-workflow.mdc` | Cursor rule (temporary-first workflow) |
| `.cursor/skills/features/mocktest-feature-mirror/` | Agent skill + `reference.md` mirror table |

**Production placement:** `@repo-folder-map` · `[[Feature/Architecture/Server-Namespace-Hierarchy]]`
