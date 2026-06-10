# Code review — reference (grep + path map)

## Dev vs prod Rojo

| Path | `default.project.json` | `production.project.json` |
|------|------------------------|---------------------------|
| `src/server_mocktest` | `ServerScriptService.Mocktest` | **omitted** |
| `src/client_mocktest` | `StarterPlayerScripts.Mocktest` | **omitted** |
| `src/shared/Mocktest` | via `ReplicatedStorage.Shared` | **same** (inert if never required) |
| `src/shared/config/MocktestPolicy.luau` | synced | synced (`enabled()` false on live places) |
| `src/server/config/MockProfile` | synced | synced (gate via `UseMockDataService` + Studio) |
| `ReplicatedStorage.BuildFlags` | absent | `BuildChannel = "production"` |
| `tools/studio/*` | not in either tree | not in either tree |

Commands:

```bash
rojo serve default.project.json          # dev
rojo build production.project.json -o Place.rbxlx   # prod-shaped place
```

---

## Mocktest layer map

```
src/shared/Mocktest/<category>/     → reusable blocks (battle/, summon/)
src/server_mocktest/<category>/     → server wiring + MocktestEntry.server.luau (root)
src/client_mocktest/<category>/     → client wiring (*.client.luau, *Boot.*)
src/shared/config/MocktestPolicy.luau → gates (Studio / dev place / Workspace attrs)
```

**Structure:** `Devlog/Feature/Moocktestlist/Mocktest-Structure.md` · **inventory:** `Devlog/Feature/Moocktestlist/Featurelist.md`

**Hard rule:** `src/server/**` and `src/client/**` must not `require(…Mocktest…)` except paths documented as prod-safe (e.g. comments only).

Prod-safe production seams (not mocktest): `AllyTaggedSummonPickClient`, `SummonVisualSmoother`, `BattleradiusProximityBattleStarter` skipping `MocktestBattleRadius` attribute.

---

## Mock data (separate from mocktest wiring)

| Kind | Location | Prod note |
|------|----------|-----------|
| Scripted profile scenarios | `src/server/config/MockProfile/` | `UseMockDataService` + `MockProfileScenarioId` in `Config.luau`; applied in Studio when flag on |
| Transient keyed tests | `*_mocktest/` | Omitted from prod Rojo |
| UI preview | `client_mocktest/ui/CardHand/` | Omitted from prod Rojo; self-boot `CardHandUiPreviewBoot.client.luau` (**L** toggle) |
| Dev battle harness | `client_mocktest/battle/BattleModeHarnessMocktest.client.luau` | Omitted from prod Rojo; gated by `Mocktest_BattleModeHarness` |

---

## Extended grep patterns

```bash
# All mocktest filenames
rg -l "Mocktest|mocktest" src --glob "*.luau"

# Requires of shared mock modules (should only hit *_mocktest*)
rg "require.*Mocktest" src --glob "*.luau"

# Mocktest-only remotes
rg "Mocktest|mocktest" src/server/Remotes

# Workspace attribute keys
rg "Mocktest_" src

# Preview / test client scripts in main client tree
rg "Preview|ModeTest" src/client --glob "*.luau" | rg -v mocktest

# Production project leaks
rg -i "mocktest|devtools" production.project.json

# Diff default vs prod structure (manual): compare tree nodes except Mocktest + DevTools

# Mirror store drift (HandApp + preview store)
rg "battle\.\w+" src/client/ui/CardHand/HandApp.luau
rg "export type BattleView" src/client_mocktest src/client/ui/CardHand
```

### Dev review: mirror store parity

When the diff touches **`HandSessionStore`**, **`HandApp`** snapshot reads, or **`*PreviewStore`** under `client_mocktest/`:

1. Run greps above.
2. Confirm preview/harness store **aliases** prod `BattleView` or returns every field `HandApp` indexes (empty `{}` not `nil` for length ops).
3. Symptom to flag: mocktest logs mount success but UI blank / React `#nil` at `HandApp` line.

See `@mocktest-feature-mirror` → **Mirror store parity**.

---

## Featurelist path

Update when mocktests change: **`Devlog/Feature/Moocktestlist/Featurelist.md`**

---

## Typical cleanup PR (production)

When user accepts cleanup suggestions, a minimal prod-prep pass often includes:

1. `MockProfile/Config.luau` → `UseMockDataService = false`
2. Confirm `production.project.json` has no Mocktest nodes
3. Remove or Studio-gate dev harness scripts in `src/client/` if still needed locally
4. Strip mock-only remotes from `Remotes/init.luau` (optional zero-surface)
5. Audit `MocktestPolicy.ALLOWED_PLACE_IDS` for live place id
6. Run production grep pass on full `src/`
7. `rojo build production.project.json` smoke in Studio
