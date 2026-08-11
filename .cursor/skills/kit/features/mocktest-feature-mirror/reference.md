# Mocktest ↔ main feature — full mirror reference

Sorted by **category folder** on disk. Entry scripts stay at `client_mocktest/` / `server_mocktest/` root.

**Canonical structure:** `Devlog/Feature/Moocktestlist/Mocktest-Structure.md`

---

## Folder tree

```
src/client_mocktest/
  MocktestEntry.client.luau
  README.md
  ui/CardHand/
    CardHandUiPreviewMocktest.luau
    CardHandUiPreviewBoot.client.luau
    HandSessionPreviewStore.luau
  battle/
    BattleModeHarnessMocktest.client.luau
    BattleRadiusSpawnMocktest.client.luau
    DamageNumberKeysMocktest.client.luau
    MockKillActiveSummonSwitchMocktest.client.luau
  summon/
    SummonHighlightHoverMocktest.client.luau
    SummonSwitchDebugClientMocktest.client.luau

src/server_mocktest/
  MocktestEntry.server.luau
  README.md
  battle/
    BattleRadiusSpawnMocktest.luau
    MockKillActiveSummonSwitchMocktest.luau
    MockKillActiveSummonSwitchBoot.server.luau
  summon/
    MockSummonPickupMocktest.luau
    MockSummonPickupBoot.server.luau
  vfx/
    VfxOrchestratorCommands.luau

src/shared/Mocktest/
  README.md
  battle/
    MocktestBattleRadiusMarkers.luau
  summon/
    MockSummonPartKeys.luau
```

---

## Rojo naming (boot vs module)

| Pattern | Example | Studio class |
|---------|---------|--------------|
| Module | `CardHandUiPreviewMocktest.luau` | ModuleScript |
| Client boot | `CardHandUiPreviewBoot.client.luau` | LocalScript |
| Server boot | `MockSummonPickupBoot.server.luau` | Script |

**Never** `Foo.luau` + `Foo.client.luau` — both become instance `Foo`; `require` breaks.

---

## Prod decoupling audit

```bash
# Must return no matches in prod trees
rg "require.*Mocktest" src/client src/server --glob "*.luau"

# Stale prod mock files (should be absent)
rg "HandSessionPreviewStore|CardHandPreview|BattleModeTest" src/client --glob "*.luau"
```

**Prod seams (OK in `src/client`):** `SessionStoreContext`, `AllyTaggedSummonPickClient`, `SummonVisualSmoother`, `BattleradiusProximityBattleStarter` (`MocktestBattleRadius` skip).

Full table: `Devlog/Feature/Moocktestlist/Mocktest-Structure.md` § Prod decoupling.

---

## Bootstrap & policy

| Path | Mirrors (production) | Policy |
|------|----------------------|--------|
| `client_mocktest/MocktestEntry.client.luau` | `Main.client.luau` (optional autostart) | `enabled()` |
| `server_mocktest/MocktestEntry.server.luau` | Server boot | per-feature `safeRequire` |
| `shared/config/MocktestPolicy.luau` | — | `Workspace.Mocktest_<Key>` |

---

## Dev menu (G) registry

Unified dev panel: **G** → `DevAdminMenuBoot` → `DevAdmin_RequestPanel` → cards with **Run**.

### Wiring files

| File | Responsibility |
|------|----------------|
| `client_mocktest/admin/DevAdminMenuBoot.client.luau` | G key, mount React panel |
| `client_mocktest/admin/DevAdminMenuApp.luau` | Tabs (All / UI / Battle), card grid |
| `client_mocktest/admin/DevAdminMenuActions.luau` | `run(key)` client dispatch |
| `server_mocktest/admin/DevAdminMenuNetwork.luau` | `clientEntries` list; panel auth |
| `server_mocktest/admin/MocktestRegistry.luau` | `serverEntries` + `run(player, key)` |

### Current menu rows (keep in sync when mocktests change)

| key | side | category | Module / notes |
|-----|------|----------|----------------|
| `CardHandUiPreview` | client | ui | `CardHandUiPreviewMocktest.toggleFromMenu()` — also **L** in boot |
| `BattleRadiusSpawn` | server | battle | `BattleRadiusSpawnMocktest.spawnForPlayer` |
| `BattleModeHarness` | info | battle | E on battleradius prompts — always on |
| `DamageNumberKeys` | info | battle | Z/X/C damage viz; V crit trace |

### Add a new harness

1. **Server action** — add `RegistryEntry` to `MocktestRegistry.ENTRIES`; implement `MocktestRegistry.run` branch; call server mocktest API.
2. **Client action** — add row to `DevAdminMenuNetwork.onRequestPanel` `clientEntries` (`side = "client"`, `category`); add `DevAdminMenuActions.run` branch; export `toggleFromMenu()` or `runFromMenu()` on mocktest module.
3. **Hotkey-only** — `clientEntries` with `side = "info"`; document keys in `description`; no `DevAdminMenuActions` branch.
4. **Remove old hotkey** from harness boot when G replaces it (see `BattleRadiusSpawnMocktest.client.luau`).

Agent checklist: `@mocktest-feature-mirror` SKILL.md § Dev menu (G) trigger wiring.

---

## Mirror store parity

**Problem:** mocktest keeps a **hand-copied** snapshot type; production store grows; prod UI (`HandApp`) assumes full shape → `#nil` or missing keys at render.

**Case study (2026-06):** `CardHandUiPreview` mounted (`previewStarted`, `CardHandPreview` in PlayerGui) but UI blank. Root cause: `HandSessionPreviewStore` lacked `summons` / `rosterSummonDefIds` while `HandApp:1348` did `#battle.summons`. **L** toggle worked; React crashed.

### When to run

| Trigger | Action |
|---------|--------|
| Edit `HandSessionStore` / exported `BattleView` | Sync `HandSessionPreviewStore` + `defaultPreviewBattleView()` |
| Edit prod module that reads `getBattleView()` | Grep mirror store for same fields |
| New `*PreviewStore` / harness store | Alias prod types; never duplicate `export type` |
| Preview “mounts” but blank | Check React Output first; then parity checklist |

### Grep (consumer → mirror)

```bash
# Fields HandApp reads from battle snapshot
rg "battle\.\w+" src/client/ui/CardHand/HandApp.luau

# Mirror store return shape
rg "getBattleView|defaultPreview" src/client_mocktest

# Duplicate BattleView definitions (should trend to zero)
rg "export type BattleView" src/client_mocktest src/client/ui/CardHand
```

### Required fields (CardHand — verify after prod changes)

Any field used with `#`, `pairs`, or dot access in `HandApp` must exist on preview `getBattleView()`:

| Field | Safe empty default |
|-------|-------------------|
| `summons`, `rosterSummonDefIds`, `benchSummonEntityIds` | `{}` |
| `summonByEntityId`, `summonHealIdSet`, `cardSoloIntroSerial`, `enemyByTargetId` | `{}` |
| `cards`, `wheels`, `enemies`, `allyUserIds` | `{}` |
| `spellCooldowns` | `nil` or `{}` (match consumer guards) |

### Type alias (recommended)

```luau
-- HandSessionPreviewStore.luau — require only after Client sync (boot defers)
local HandSessionStore = require(
	Players.LocalPlayer:WaitForChild("PlayerScripts")
		:WaitForChild("Client")
		:WaitForChild("ui")
		:WaitForChild("CardHand")
		:WaitForChild("HandSessionStore")
)
export type BattleView = HandSessionStore.BattleView
export type CardEntry = HandSessionStore.CardEntry
-- … other exported aliases as needed
```

`getBattleView(): BattleView` must return a **complete** table; Luau then errors at compile time if prod adds a required key and preview `return {` omits it.

### Debug scopes (CardHand preview)

`CardHandUiPreview`, `CardHandUiPreviewBoot` — `previewStarted` without React error = parity OK.

---

## UI — `client_mocktest/ui/CardHand/`

| File | Mirrors | Policy key |
|------|---------|------------|
| `CardHandUiPreviewMocktest.luau` | `HandApp`, `CardHand` | `CardHandUiPreview` |
| `CardHandUiPreviewBoot.client.luau` | self-boot → `init()` | `CardHandUiPreview` |
| `HandSessionPreviewStore.luau` | `HandSessionStore` (full `BattleView`) | — |

- **Toggle:** **L** (inventory/chat often eats **I**).
- **Debug:** `DebugLog` scopes `CardHandUiPreview`, `CardHandUiPreviewBoot`.
- **Store rule:** preview `BattleView` must include summons/roster fields — `HandApp` indexes `battle.summons` / `rosterSummonDefIds`.

**Studio require:** `game.StarterPlayer.StarterPlayerScripts.Mocktest.ui.CardHand.CardHandUiPreviewMocktest`

---

## Battle — `client_mocktest/battle/`, `server_mocktest/battle/`, `shared/Mocktest/battle/`

| File | Side | Mirrors | Policy key |
|------|------|---------|------------|
| `BattleModeHarnessMocktest.client.luau` | client | `CardHand.start` / exit | `BattleModeHarness` |
| `BattleRadiusSpawnMocktest.client.luau` | client | Remote fire via **G** menu (script inert) | `BattleRadiusSpawn` |
| `BattleRadiusSpawnMocktest.luau` | server | Proximity pillars | `BattleRadiusSpawn` |
| `MocktestBattleRadiusMarkers.luau` | shared | Pillar geometry | — |
| `DamageNumberKeysMocktest.client.luau` | client | `DamageNumbers/` | `DamageNumberKeys` |
| `MockKillActiveSummonSwitchMocktest` (client + server) | both | Death-promote path | `ActiveSummonKillSwitch` |
| `MockKillActiveSummonSwitchBoot.server.luau` | server | lazy server boot | `ActiveSummonKillSwitch` |

**Shared require:** `ReplicatedStorage.Shared.Mocktest.battle.MocktestBattleRadiusMarkers`

---

## Summon — `client_mocktest/summon/`, `server_mocktest/summon/`, `shared/Mocktest/summon/`

| File | Side | State | Policy key |
|------|------|-------|------------|
| `SummonSwitchInput.luau` | prod | **Promoted** | — |
| `SummonSwitchDebugClientMocktest.client.luau` | client | active | `SummonSwitchDebugClient` |
| `MockSummonPickupMocktest.luau` | server | active | `SummonMockPickup` |
| `MockSummonPickupBoot.server.luau` | server | self-boot | `SummonMockPickup` |
| `MockSummonPartKeys.luau` | shared | active | — |
| `SummonHighlightHoverMocktest.client.luau` | client | active | `SummonHighlightHover` |
| `AllyTaggedSummonPickClient` | prod | **Prod seam** | — |

**Shared require:** `ReplicatedStorage.Shared.Mocktest.summon.MockSummonPartKeys`

---

## VFX — `server_mocktest/vfx/`

| File | Mirrors | Studio require |
|------|---------|----------------|
| `VfxOrchestratorCommands.luau` | `TaggedVfxOrchestrator` | `game.ServerScriptService.Mocktest.vfx.VfxOrchestratorCommands` |

---

## Profile / mock data

| Path | Notes |
|------|-------|
| `server/config/MockProfile/` | Not under `*_mocktest`; `UseMockDataService` + scenarios |

---

## New mocktest placement

1. Pick category folder (`ui/CardHand`, `battle`, `summon`, `vfx`).
2. Shared pure helper → `shared/Mocktest/<category>/` if reusable.
3. Module `*Mocktest.luau` + optional `*Boot.client.luau` / `*Boot.server.luau` in matching `*_mocktest/<category>/`.
4. Wire server starts in `MocktestEntry.server` only if not self-booting.
5. **Dev menu (G)** — register trigger: `MocktestRegistry` / `DevAdminMenuNetwork` / `DevAdminMenuActions` (see § Dev menu registry).
6. New hotkey → run `@input-collision-check` first; prefer G menu over new hotkeys when the harness is a one-shot or toggle.
7. Update `Featurelist.md` + category README row.

---

## Grep: refresh inventory

```bash
Get-ChildItem -Recurse src/client_mocktest,src/server_mocktest,src/shared/Mocktest -Filter *.luau
rg "MocktestPolicy\.Features\." src
```
