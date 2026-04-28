# Mocktest pipeline (layers)

Use this layout so **custom mock behavior** (heal, spawn parts, enemies, remotes) stays organized and **reusable** pieces live in one place.

## 1. `src/shared/Mocktest/` (reusable building blocks)

- **Pure helpers:** world parts, layout math, tag names, small pure functions.
- **No** `RemoteEvent` wiring, **no** `MocktestPolicy` gates (those stay in mocktest folders).
- **Prod sync:** this folder is under `ReplicatedStorage.Shared` in **both** `default` and `production` Rojo projects. It is harmless if **never required** from shipping `Server/**` or `Client/**` code.
- **Rule:** only `*_mocktest`, `server_mocktest`, optional dev bridges, or docs should `require` these modules.

Example: `MocktestBattleRadiusMarkers.luau` — cylinder ring creation; server mocktest owns remote + player cleanup.

Future examples: `MocktestEnemySpawn.luau` (placeholder parts for “spawn enemy” scenarios), heal test payloads, etc.

## 2. `src/server_mocktest/` + `src/client_mocktest/` (wiring only)

- **Remotes** (client fires, server listens), **input keys**, **Start/stop**, **Janitor**, **`MocktestPolicy` / `featureEnabled`**.
- **Imports** shared `Mocktest/*` for the heavy lifting.
- **Omitted** from `production.project.json` → **not present** in published prod place.

## 3. `src/shared/config/MocktestPolicy.luau`

- Global + per-feature **gates** (`Workspace.Mocktest_*` when iterating in Studio).
- Shipped in prod; **`enabled()`** false on live public places → no mock activation.

## 4. Ally summon targeting (production)

- **`SummonVisualSmoother`** tags the **local player's** smooth summon display with **`ally`**.
- **`Client/ui/CardHand/AllyTaggedSummonPickClient`** ray-picks tagged meshes; **`HandApp`** sends `summonEntityId` + world center so **`TargetResolver`** resolves heals server-side.

## 5. Inventory

See `Feature/Mocktest/Featurelist.md` and `Devlog/Feature/CoreLog/Mocktest-Inventory.md`.
