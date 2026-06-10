# Mocktest pipeline (layers)

Use this layout so **custom mock behavior** (heal, spawn parts, enemies, remotes) stays organized and **reusable** pieces live in one place.

## 1. `src/shared/Mocktest/` (reusable building blocks)

Sorted by feature area (same names as `client_mocktest/` / `server_mocktest/`):

```
shared/Mocktest/
  battle/     MocktestBattleRadiusMarkers.luau
  summon/     MockSummonPartKeys.luau
```

- **Pure helpers:** world parts, layout math, tag names, small pure functions.
- **No** `RemoteEvent` wiring, **no** `MocktestPolicy` gates (those stay in mocktest folders).
- **Prod sync:** synced via `ReplicatedStorage.Shared` in both Rojo projects — harmless if prod never `require`s.
- **Rule:** only `*_mocktest` wiring may `require` these modules.

## 2. `src/server_mocktest/` + `src/client_mocktest/` (wiring only)

Sorted by feature area. **Entry scripts stay at folder root**; everything else goes in a category subfolder.

```
client_mocktest/          server_mocktest/
  MocktestEntry.client      MocktestEntry.server
  ui/CardHand/              battle/
  battle/                   summon/
  summon/                   vfx/
```

See `src/client_mocktest/README.md` and `src/server_mocktest/README.md` for per-folder script lists.

- **Remotes**, keys, Janitor, **`MocktestPolicy`** gates.
- **Imports** `Shared.Mocktest.<category>.*` for heavy lifting.
- **Omitted** from `production.project.json`.

## 3. `src/shared/config/MocktestPolicy.luau`

- Global + per-feature **gates** (`Workspace.Mocktest_*` when iterating in Studio).
- Shipped in prod; **`enabled()`** false on live public places → no mock activation.

## 4. Ally summon targeting (production)

- **`SummonVisualSmoother`** tags the **local player's** smooth summon display with **`ally`**.
- **`Client/ui/CardHand/AllyTaggedSummonPickClient`** ray-picks tagged meshes; **`HandApp`** sends `summonEntityId` + world center so **`TargetResolver`** resolves heals server-side.

## 5. Feature mirror (by main feature area)

Mocktests are grouped by what they exercise — not by folder name alone.

| Category | Main feature (prod) | Mocktest location |
|----------|---------------------|-------------------|
| UI — CardHand HUD | `HandApp`, `CardHand` bootstrap | `client_mocktest/ui/CardHand/` |
| Battle — flow | `CardHand.start`, proximity starter | `client_mocktest/battle/BattleModeHarnessMocktest` |
| Battle — zones | `BattleradiusProximityBattleStarter` | `client_mocktest/battle/` + `server_mocktest/battle/` + `shared/Mocktest/battle/` |
| Battle — feedback | `DamageNumbers` | `client_mocktest/battle/DamageNumberKeysMocktest` |
| Battle — summon KO | `recoverActiveSummonIfDeadAfterDamage` | `client_mocktest/battle/` + `server_mocktest/battle/` |
| Summon — switch | `SummonSwitchInput` (**promoted**) | `client_mocktest/summon/SummonSwitchDebugClientMocktest` |
| Summon — pickup | Roster / profile grant | `server_mocktest/summon/` + `shared/Mocktest/summon/` |
| Summon — targeting | `AllyTaggedSummonPickClient` (**prod seam**) | `client_mocktest/summon/SummonHighlightHoverMocktest` |
| VFX | `TaggedVfxOrchestrator` | `server_mocktest/vfx/VfxOrchestratorCommands` |
| Profile data | `ProfileService` | `server/config/MockProfile/` (not `*_mocktest`) |

**Cursor:** `@mocktest-feature-mirror` — full table in `.cursor/skills/features/mocktest-feature-mirror/reference.md`.  
**Mocktest structure:** `Devlog/Feature/Moocktestlist/Mocktest-Structure.md`

## 6. Inventory

See `Devlog/Feature/Moocktestlist/Featurelist.md` and `Devlog/Feature/CoreLog/Mocktest-Inventory.md`.
