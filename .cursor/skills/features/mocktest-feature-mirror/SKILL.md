---
name: mocktest-feature-mirror
description: >-
  [Luau][Roblox][Mocktest] Fast-feedback loop — map mocktests to main features (UI, battle, summon, VFX,
  profile), place code in the layered pipeline, add MocktestPolicy keys, and keep prod decoupled. Use when
  the user says mocktest, prototype, fast feedback, dev harness, or asks which mocktest mirrors a feature;
  when adding/changing `*_mocktest` or `Shared/Mocktest`; when promoting mocktest → production; when a mock
  harness calls prod UI with a fake store (`HandSessionPreviewStore`, preview snapshot); when prod store
  types change (`HandSessionStore.BattleView`) or preview mounts but shows blank UI / React nil errors;
  when wiring or updating Dev Admin Menu (G) mocktest triggers (`DevAdminMenu*`, `MocktestRegistry`).
  Pair with `@code-review` (prod cleanup), `@mocktest-temporary-workflow` rule. NOT for final production
  architecture without explicit promote request.
---

# Mocktest ↔ main feature mirror

Mocktests exist for **fast feedback** on real systems — not parallel architectures. Each mocktest **mirrors** a slice of a main feature area, lives in the **dev-only Rojo tree**, and calls **production modules** where possible.

**Canonical inventory (by category):** `reference.md`  
**Flat index:** `Devlog/Feature/Moocktestlist/Featurelist.md`  
**Structure doc:** `Devlog/Feature/Moocktestlist/Mocktest-Structure.md`  
**Layers:** `src/shared/Mocktest/README.md`  
**Policy:** `src/shared/config/MocktestPolicy.luau`

---

## Layer pipeline (always apply)

| Layer | Path | Ships prod? | Contains |
|-------|------|-------------|----------|
| **Shared blocks** | `src/shared/Mocktest/` | Yes (inert) | Parts, tags, pure helpers — **no remotes, no policy** |
| **Client wiring** | `src/client_mocktest/` | **No** | Keys, UI harness, `MocktestEntry.client.luau` |
| **Server wiring** | `src/server_mocktest/` | **No** | Remotes, spawn logic, `MocktestEntry.server.luau` |
| **Mock profile data** | `src/server/config/MockProfile/` | Yes (Studio-gated) | Scripted save shapes — **not** `*_mocktest` |
| **Production** | `src/client/`, `src/server/` | Yes | Real feature; **never** `require` mocktest modules |

**Prod Rojo:** `production.project.json` omits `ServerScriptService.Mocktest` and `StarterPlayerScripts.Mocktest`.

---

## Folder layout (sort by category)

**Entry scripts only at mocktest root.** All other files go in the category folder that mirrors production.

| Category | `client_mocktest/` | `server_mocktest/` | `shared/Mocktest/` |
|----------|-------------------|--------------------|--------------------|
| Bootstrap | `MocktestEntry.client.luau` | `MocktestEntry.server.luau` | — |
| UI — CardHand | `ui/CardHand/` | — | — |
| Battle | `battle/` | `battle/` | `battle/` |
| Summon | `summon/` | `summon/` | `summon/` |
| VFX | — | `vfx/` | — |
| Profile data | — | — | — (`server/config/MockProfile/`) |

README per tree: `src/client_mocktest/README.md`, `src/server_mocktest/README.md`.

**Require paths (Rojo):** `Shared.Mocktest.battle.MocktestBattleRadiusMarkers`, `StarterPlayerScripts.Mocktest.ui.CardHand.CardHandUiPreviewMocktest`, `ServerScriptService.Mocktest.vfx.VfxOrchestratorCommands`.

---

## Feature categories (mirror map)

Use this to decide **where a new mocktest belongs** and **what prod code it exercises**.

| Category | Main feature (prod) | Active mocktests | Policy key(s) |
|----------|---------------------|------------------|---------------|
| **Bootstrap** | `Main.client.luau`, server boot | `MocktestEntry.client` / `.server` | — (global `enabled()`) |
| **UI — CardHand HUD** | `bootstrap/CardHand`, `ui/CardHand/HandApp`, `HandSessionStore` | `CardHandUiPreviewMocktest` + `CardHandUiPreviewBoot` (**L**), `HandSessionPreviewStore` (full `BattleView`) | `CardHandUiPreview` |
| **Battle — flow & entry** | `CardHand.start`, `BattleradiusProximityBattleStarter` | `BattleModeHarnessMocktest` | `BattleModeHarness` |
| **Battle — zones & pillars** | `BattleradiusProximityBattleConfig`, proximity race remotes | `BattleRadiusSpawnMocktest` + `MocktestBattleRadiusMarkers` | `BattleRadiusSpawn` |
| **Battle — combat feedback** | `client/DamageNumbers/` | `DamageNumberKeysMocktest` | `DamageNumberKeys` |
| **Battle — summon death loop** | `BattleSession`, `recoverActiveSummonIfDeadAfterDamage` | `MockKillActiveSummonSwitchMocktest` | `ActiveSummonKillSwitch` |
| **Summon — switch** | `bootstrap/SummonSwitchInput` (**promoted**) | `SummonSwitchDebugClientMocktest` (logs only) | `SummonSwitchDebugClient` |
| **Summon — world pickup** | `SummonRoster`, profile grants | `MockSummonPickupMocktest` + `MockSummonPartKeys` | `SummonMockPickup` |
| **Summon — targeting UX** | `AllyTaggedSummonPickClient`, `SummonVisualSmoother` (**prod seam**) | `SummonHighlightHoverMocktest` (ray/highlight dev) | `SummonHighlightHover` |
| **VFX** | `shared/vfx/`, `TaggedVfxOrchestrator` | `VfxOrchestratorCommands` (Command Bar) | — (Studio module) |
| **Profile / mock data** | `bootstrap/Core/ProfileService`, `ProfileConfig` | `server/config/MockProfile/` (`UseMockDataService`) | Config only |

Full path table and lifecycle states: **`reference.md`**.

---

## Lifecycle states

| State | Meaning | Agent action |
|-------|---------|--------------|
| **Active mocktest** | Dev-only wiring in `*_mocktest` | Keep gated; update Featurelist |
| **Shared block** | Reusable helper in `Shared/Mocktest` | Prod must not require it |
| **Prod seam** | Intentional prod code for dev-overlap (ally tag pick) | Do not move to mocktest |
| **Promoted** | Logic moved to `src/client` or `src/server` | Remove mocktest; note in Featurelist |
| **Mock data** | `MockProfile` scenarios | Studio + config flag; separate from mocktest folders |

---

## Workflow: user asks for a mocktest

1. **Classify** — which category in the table above? (UI / battle / summon / VFX / profile)
2. **Mirror prod** — list the prod modules the mocktest will call (do not reimplement battle math in mocktest).
3. **Pick layer** — blocks → `Shared/Mocktest/<category>/`; wiring → `client_mocktest/<category>/` or `server_mocktest/<category>/`.
4. **Name** — module `*Mocktest.luau`; self-boot `*Boot.client.luau` / `*Boot.server.luau` (**never** same base name as module — Rojo maps both to one instance name and `require` breaks).
5. **Gate** — early return if `not MocktestPolicy.enabled()` or `not featureEnabled(key)`.
6. **Entry** — server: `MocktestEntry.server.luau`; client: self-boot `.client.luau` or `MocktestEntry.client.luau`.
7. **Dev menu (G)** — link harness to the unified panel (see workflow below); prefer G **Run** over per-harness hotkeys.
8. **Decouple prod** — no `require` from `src/client` or `src/server` into mocktest; mocktest listens for prod signals to tear down (see `CardHandUiPreviewMocktest`).
9. **Document** — add row to **Featurelist** under the right category; run `@code-review` dev pass.
10. **Mirror store parity** — if the mocktest feeds prod UI (see workflow below), alias prod types and run the parity checklist.

---

## Workflow: Dev menu (G) trigger wiring

**Press G** opens the dev mocktest panel (`DevAdminMenuBoot.client.luau`). Every mocktest that has a **trigger** (spawn, toggle UI, one-shot action) should appear there — not as a separate mystery hotkey.

**Canonical wiring files:**

| Role | Path |
|------|------|
| G toggle + mount | `client_mocktest/admin/DevAdminMenuBoot.client.luau` |
| Panel UI (cards, Run) | `client_mocktest/admin/DevAdminMenuApp.luau` |
| Client Run dispatch | `client_mocktest/admin/DevAdminMenuActions.luau` |
| Panel payload (client rows) | `server_mocktest/admin/DevAdminMenuNetwork.luau` → `onRequestPanel` |
| Server Run dispatch | `server_mocktest/admin/MocktestRegistry.luau` |

**Flow:** G → `DevAdmin_RequestPanel` → server returns `serverEntries` + `clientEntries` → card **Run** → client `Actions.run(key)` or `Actions.runServer(key)` → mocktest module.

### Pick trigger kind

| Kind | Menu `side` | Run button? | Wire in |
|------|-------------|-------------|---------|
| **Server action** (spawn, grant, server VFX) | `server` | Yes → remote | `MocktestRegistry` `ENTRIES` + `run(player, key)` |
| **Client action** (toggle UI panel, local harness) | `client` | Yes → local | `DevAdminMenuNetwork` `clientEntries` + `DevAdminMenuActions.run()` + mocktest API |
| **Hotkey / always-on** (E prompts, Z/X/C keys) | `info` | No — docs only | `DevAdminMenuNetwork` `clientEntries` with `side = "info"` |
| **Command Bar / no UI trigger** | — | Skip menu | Note in Featurelist only (e.g. `VfxOrchestratorCommands`) |

Use the same **`key` string** everywhere (`CardHandUiPreview`, `BattleRadiusSpawn`, …) — it must match `MocktestPolicy.Features.*` usage and the `run()` / `toggleFromMenu()` branch.

### Checklist (add / update / remove mocktest)

```
Dev menu (G) sync:
- [ ] 1. Classify trigger kind (server / client / info / skip)
- [ ] 2. key is stable and matches policy feature id
- [ ] 3. Server runnable → MocktestRegistry ENTRIES (label, description, policyKey) + run() handler
- [ ] 4. Client runnable → clientEntries row (label, description, policyKey, category ui|battle|summon) + DevAdminMenuActions.run() branch
- [ ] 5. Mocktest exports toggleFromMenu() or runFromMenu() for menu dispatch (init-if-lazy inside)
- [ ] 6. Hotkey-only harness → info row; describe keys in description; remove duplicate menu hotkeys from harness boot
- [ ] 7. Remove mocktest → delete registry row, clientEntries row, Actions branch, and menu API on module
- [ ] 8. Featurelist § Admin — note G menu linkage when new or behavior changes
```

### Client menu API (pattern)

`CardHandUiPreviewMocktest.toggleFromMenu()` is the reference — lazy-init then toggle:

```luau
function MyMocktest.toggleFromMenu()
	if not _initialized then
		MyMocktest.init()
	end
	doActionOrToggle()
end
```

`DevAdminMenuActions.run(key)` should `require` the mocktest module and call `toggleFromMenu` / `runFromMenu`; return `{ ok = false, code = "…" }` when unavailable.

### Server menu API (pattern)

`MocktestRegistry.run(player, key)` calls server module entry points (e.g. `spawnMod.spawnForPlayer(player)`). Keep spawn logic in the mocktest module; registry stays a thin router.

### Prefer G over per-harness keys

When a harness moves to the menu, make the old hotkey script **inert** (early `return` + comment pointing to G). Example: `BattleRadiusSpawnMocktest.client.luau`.

Full file map and current rows: **`reference.md` § Dev menu registry**.

---

## Workflow: mirror store parity (fake store → prod consumer)

Use when a mocktest **injects in-memory state** into a production module (`HandApp` + `HandSessionPreviewStore`, future preview/harness stores).

**Symptoms (misleading):** toggle/logs say mounted; `ScreenGui` exists; **nothing visible** or React error `attempt to get length of a nil value` — often **schema drift**, not input/boot failure.

```
Mirror-store parity:
- [ ] 1. Identify prod consumer + prod store type (e.g. HandApp ← HandSessionStore.BattleView)
- [ ] 2. Grep consumer for `battle.` / `store.getBattleView()` field access
- [ ] 3. Compare mirror store `getBattleView()` / `default*View()` — every indexed field must be `{}` or value, never nil for `#` / pairs
- [ ] 4. Prefer type alias from prod module (mocktest MAY require prod; prod must NOT require mocktest)
- [ ] 5. Boot order: mirror store required only after prod tree exists (e.g. after PlayerScripts.Client)
- [ ] 6. Smoke: toggle preview / harness; no React stack from prod consumer line
```

**Preferred pattern (CardHand preview):**

```luau
local HandSessionStore = require(/* Client.ui.CardHand.HandSessionStore */)
export type BattleView = HandSessionStore.BattleView
```

**Anti-pattern:** duplicate `export type BattleView` in mocktest + inject via `:: any` — Luau will not catch drift when prod adds fields.

Full grep table and case study: **`reference.md` § Mirror store parity**.

---

## Workflow: user says "promote to production"

1. Move behavior into prod module(s) in the **same category** as the mirror map.
2. Delete or slim mocktest wiring; remove `MocktestPolicy` key if unused.
3. Update Featurelist (**Promoted** row).
4. Run `@code-review` **production** pass.

---

## Workflow: recognize pattern in a diff

When reviewing changed files, tag each mocktest-related path:

```text
src/shared/Mocktest/          → shared block (category: see reference)
src/client_mocktest/          → client wiring (match category)
src/server_mocktest/          → server wiring (match category)
src/server/config/MockProfile → mock data (not mocktest folder)
src/client/ or src/server/    → prod — flag any require(Mocktest*) as P0
```

If the change touches a **main feature** that already has a mocktest row in `reference.md`, check whether the mocktest still mirrors the prod API or needs updating.

If the diff edits **`HandSessionStore`**, **`HandApp`** battle snapshot access, or any **`*PreviewStore` / `*HarnessStore`**, run **mirror store parity** (above) before closing.

---

## Pair skills & rules

| Need | Use |
|------|-----|
| Ship / leak check | `@code-review` production |
| Package APIs in mocktest | `@package-docs` + Janitor rule |
| UI layout from Studio scrape | `@studio-scrape-to-ui` (prod UI); preview uses `CardHandUiPreview` |
| New hotkey / key rebinding | `@input-collision-check` before assigning `KeyCode` |
| VFX emit path | `@vfx-orchestrator-wiring` |
| Always-on mocktest rule | `.cursor/rules/mocktest-temporary-workflow.mdc` |

---

## Agent output (adding mocktest)

When implementing, state briefly:

1. **Category** (e.g. Battle — zones)
2. **Mirrors** (prod paths)
3. **Layers** (shared block / client / server)
4. **Policy key** + Workspace attr name
5. **G menu** — trigger kind + files touched (`MocktestRegistry` / `DevAdminMenuNetwork` / `DevAdminMenuActions`)
6. **Featurelist** section updated
