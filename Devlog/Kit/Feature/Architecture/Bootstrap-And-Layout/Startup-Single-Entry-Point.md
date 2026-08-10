---
title: "Startup & Single-Entry-Point Behavior (Namespace-Script Hierarchy)"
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
> **Why:** Startup order vs profile readiness.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/profileservice]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# Startup & Single-Entry-Point Behavior (Namespace-Script Hierarchy)

Guideline for how the single-entry-point bootstrap pattern should behave under the Namespace-Script hierarchy.

> **Agents:** Layer 2 of `@feature-module-packing` — app entry (`Main.client` / phased startup). Layer 1 (feature workers) in same skill.

---

## Structure

Under the Namespace-Script hierarchy:

- **`Main.client.luau`** / **`Main.server.luau`** — Single entry point (orchestrator)
- **`bootstrap/`** — Child folder containing system modules (UnitSpawn, CoinsUI, IceSlide, ProfileService, etc.)
- Each bootstrap module exposes `start()` and is required by the entry script

```
Client (or Server)
├── init.client.luau    ← single entry point
└── bootstrap/
    ├── UnitSpawn
    ├── CoinsUI
    ├── IceSlide
    └── ...
```

---

## Grouped Orchestrator (Recommended)

Keep one orchestrator, but split startup into named phases so the file stays readable at 20+ systems:

- `startCore()` - required services and state dependencies
- `startGameplay()` - gameplay systems that can run in parallel
- `startUI()` - client-facing systems that can run in parallel

```lua
local function spawnAll(modules)
    for _, mod in ipairs(modules) do
        task.spawn(mod.start)
    end
end

local function startCore()
    ProfileServiceBootstrap.start() -- blocks until ready
end

local function startGameplay()
    spawnAll({ UnitSpawnBootstrap, IceSlideBootstrap, JumpCoinBootstrap })
end

local function startUI()
    spawnAll({ CoinsUIBootstrap, DamageNumbersBootstrap })
end

startCore()
startGameplay()
startUI()
```

This keeps "one entry point" while avoiding a long, flat list of startup calls.

---

## Parallel Bootstrap (Required)

**Systems must start in parallel**, not sequentially.

### Why

- **Sequential** `start()` calls block each other. Total startup time = sum of all module waits.
- **Parallel** `start()` calls run at once. Total startup time ≈ slowest module.

### Implementation

Use `task.spawn()` so each `start()` runs without blocking the next:

```lua
-- init.client.luau
local bootstrap = script:WaitForChild("bootstrap")

local UnitSpawnBootstrap = require(bootstrap:WaitForChild("UnitSpawn"))
local CoinsUIBootstrap = require(bootstrap:WaitForChild("CoinsUI"))
local IceSlideBootstrap = require(bootstrap:WaitForChild("IceSlide"))

-- Parallel: all start at once
task.spawn(UnitSpawnBootstrap.start)
task.spawn(CoinsUIBootstrap.start)
task.spawn(IceSlideBootstrap.start)
```

### Do not do this

```lua
-- BAD: sequential, blocks chain
UnitSpawnBootstrap.start()
CoinsUIBootstrap.start()
IceSlideBootstrap.start()
```

---

## Bootstrap Module Rules

1. **`start()` may block** — It can use `WaitForChild`, `task.wait()`, etc. That is fine as long as the orchestrator uses `task.spawn()` so one module does not block others.

2. **Keep `require()` fast** — Avoid long `WaitForChild` or heavy work at module top level. If needed, defer to `start()`.

3. **Dependencies** — If module A must run before B, run A first and await it, then spawn B. Only use sequential order when there is a real dependency.

4. **Timeouts** — Use short timeouts (e.g. 5s) for `WaitForChild` so failures fail fast instead of blocking for 30+ seconds.

---

## Scaling: Many Bootstrap Modules (e.g. 100+)

`task.spawn` is lightweight. Luau handles hundreds of coroutines without issue. The limits are **design**, not runtime.

### 1. Heavy Work in `require` Top-Level

**Problem:** `require()` runs the module's top-level code **synchronously** before returning. The entry script does `require(A)`, `require(B)`, … sequentially. If each module does heavy work at top level, the sum blocks the whole chain.

**What counts as heavy:**
- `WaitForChild` with no timeout (can block indefinitely)
- `WaitForChild` with long timeout (e.g. 30s)
- Creating many instances
- Requiring many other modules (each runs its top level)
- Expensive computations

**Fix:** Keep top-level code minimal. Move waits and setup into `start()`.

```lua
-- BAD: blocks require chain
local Shared = ReplicatedStorage:WaitForChild("Shared")  -- can block
local Heavy = require(Shared:WaitForChild("HeavyModule"))

-- GOOD: defer to start()
local function start()
    local Shared = ReplicatedStorage:WaitForChild("Shared", 5)
    local Heavy = require(Shared:WaitForChild("HeavyModule"))
    -- ... setup
end
```

### 2. Dependencies That Must Run First

**Problem:** Some modules depend on others. E.g. 50 systems need `Profiles[player]` from ProfileService. If all 50 spawn at once, they may run before ProfileService has set up profiles.

**Fix:** Run dependencies first (blocking), then spawn the rest in parallel.

```lua
-- ProfileService must finish before anything that uses Profiles
ProfileServiceBootstrap.start()  -- blocks until ready, or use a short init phase

-- Now safe to spawn systems that depend on profiles
task.spawn(CoinsUI.start)
task.spawn(JumpCoinHandler.start)
-- ...
```

**When to await:**
- Core services (ProfileService, DataStore, remotes)
- Shared state other modules read
- Order matters for correctness

**When to spawn:**
- Independent systems
- Systems that wait for their own dependencies (e.g. `WaitForChild` inside `start()`)

### Dependency rule of thumb

- Put dependency providers in `startCore()` (ProfileService, remotes, shared registries).
- Put dependency consumers in parallel phases (`startGameplay()`, `startUI()`).
- If a module needs strict order, move that order into the orchestrator explicitly.

### 3. How You Organize and Group Them

**Problem:** 100 flat `require` + `task.spawn` lines are hard to maintain and reason about.

**Fix:** Group by feature or layer. Use helper functions or tables.

```lua
-- Group by feature
local function startCore()
    ProfileServiceBootstrap.start()
    PlayerBaseBootstrap.start()
end

local function startGameplay()
    task.spawn(UnitSpawnBootstrap.start)
    task.spawn(IceSlideBootstrap.start)
    task.spawn(UnitFollowerBootstrap.start)
end

local function startUI()
    task.spawn(CoinsUIBootstrap.start)
    -- ...
end

startCore()       -- blocking, sets up shared state
startGameplay()   -- parallel
startUI()         -- parallel
```

### Suggested folder growth path

As the project grows, keep `bootstrap/` but group by subfolder:

```
bootstrap/
├── Core/
├── Gameplay/
├── UI/
└── World/
```

This is optional early on, but strongly recommended once startup modules exceed ~15.

**Optional: batch with light staggering** if many systems create instances at once and you want to smooth the spike:

```lua
local bootstraps = { Mod1, Mod2, Mod3, ... }
for i, mod in ipairs(bootstraps) do
    task.spawn(mod.start)
    if i % 10 == 0 then
        task.wait()  -- brief yield between batches
    end
end
```

---

## Relation to Namespace-Script Hierarchy

- **Namespace** — Each bootstrap module is a feature/system (e.g. IceSlide, CoinsUI).
- **Orchestrator** — The entry script (`init.client` / `init.server`) coordinates when systems start; it does not implement their logic.
- **Workers** — Bootstrap modules contain the logic; the entry script only requires and starts them.

See also: [Module-workers-orchestration.md](Module-workers-orchestration.md), [Namespace-Scripting-hierarchy.md](Namespace-Scripting-hierarchy.md).
