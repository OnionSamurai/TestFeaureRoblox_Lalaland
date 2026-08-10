---
title: "Server & Client Namespace Hierarchy"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/profile
packages:
  - profileservice
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/package-docs/profileservice]]"
---
## Packages in use

> [!abstract]- profileservice
> **Why:** **`ProfileService`** in bootstrap tree.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/profileservice]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# Server & Client Namespace Hierarchy

> **Agents:** `@repo-folder-map` — where files go; startup phases: `@feature-module-packing` Layer 2.

**Naming:** this doc uses **namespace** for feature folder naming inside `src/*`; `@repo-folder-map` is the physical repo tree placement skill.

Both server and client use a **single-entry orchestrator** plus feature bootstrap modules.

---

## Current Structure (Project Snapshot)

```txt
src/server/
├── Main.server.luau
├── Remotes/
│   └── init.luau
├── runTests/
│   ├── Main.server.luau
│   └── Config.luau
├── config/
│   └── CoinConfig.luau
└── bootstrap/
    ├── Core/
    │   └── ProfileService.luau
    └── Economy/
        └── Coin.luau

src/client/
├── Main.client.luau
└── bootstrap/
    ├── UnitSpawn.luau
    ├── CoinsUI.luau
    ├── JumpCoin.luau
    ├── DamageNumbers.luau
    ├── IceSlide.luau
    └── World/Environmment/IceSlide.luau
```

---

## Role Boundaries

- **Orchestrator** (`Main.client.luau`, `Main.server.luau`)
  - Requires bootstrap modules.
  - Controls startup order and dependency phases.
  - Contains no feature logic.

- **Bootstrap modules** (`bootstrap/**`)
  - Own one feature/system.
  - Expose `start()` and optional event hooks.
  - Keep top-level `require` fast.

- **Shared domain modules** (`src/shared/**`)
  - Hold reusable game rules and domain logic.
  - Avoid direct startup side effects.

---

## Scalable Target Layout

When module count grows, keep the same entry scripts and group children by domain:

```txt
src/server/bootstrap/
├── Core/
├── Gameplay/
└── Economy/

src/client/bootstrap/
├── Core/
├── Gameplay/
├── UI/
└── World/
```

This keeps the orchestrator stable while allowing teams/features to scale independently.

---

## Startup Convention

Use phase-based startup in orchestrators:

1. **Core (blocking)**: profile/data/remotes/services
2. **Gameplay (parallel)**: mechanics and world behavior
3. **UI (parallel)**: presentation and effects

Use sequential startup only when correctness depends on order.

---

## Rojo Mapping Notes

| Repo | Studio (`default.project.json`) |
|------|----------------------------------|
| `src/server/` | `ServerScriptService.Server` |
| `src/client/` | `StarterPlayerScripts.Client` |
| `src/shared/` | `ReplicatedStorage.Shared` |
| `src/server_mocktest/` | `ServerScriptService.Mocktest` *(dev only)* |
| `src/client_mocktest/` | `StarterPlayerScripts.Mocktest` *(dev only)* |
| `src/shared/Mocktest/` | `ReplicatedStorage.Shared.Mocktest` |

`production.project.json` omits both `Mocktest` Studio folders.

Keep entry scripts as first-class namespace roots; keep `bootstrap` as child namespace.

**Mocktest structure:** `[[Kit/Feature/Moocktestlist/Mocktest-Structure]]` · **inventory:** `[[Kit/Feature/Moocktestlist/Featurelist]]` · agent `@mocktest-feature-mirror`
