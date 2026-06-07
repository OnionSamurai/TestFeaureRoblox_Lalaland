---
name: feature-module-packing
description: >-
  [Luau][Roblox][Architecture] Two orchestration layers — (1) feature namespace + worker modules +
  thin feature bootstrap, (2) app entry Main.client/server phased startup with parallel task.spawn.
  Use for new feature folders, god-script splits, IceSlide workers, adding bootstrap.start to Main,
  startCore/startGameplay/startUI, or namespace/module workers. NOT for cross-feature authority
  (scope-layer-design) or VFX asset tags (vfx-orchestrator-wiring). Monster example:
  Monster-Behavior-Component-Architecture.
disable-model-invocation: true
---

# Orchestration layers (feature + app startup)

Two **scopes**, same philosophy: **thin orchestrator, heavy workers elsewhere**.

| Layer | Scope | Entry | Doc |
|-------|--------|-------|-----|
| **1 — Feature** | One mechanic/system | `bootstrap/FeatureName.luau` | Namespace + Module-workers |
| **2 — App** | Whole client/server boot | `Main.client.luau` / `Main.server.luau` | Startup-Single-Entry-Point |

```text
Main.client (Layer 2 — app orchestrator)
  └─ task.spawn(IceSlideBootstrap.start)   (Layer 1 — feature orchestrator)
        └─ MovementMode → IceMovement         (workers)
```

---

# Layer 1 — Feature module packing

**Canonical docs:**
- `Devlog/Feature/Architecture/Namespace-Scripting-hierarchy.md`
- `Devlog/Feature/Architecture/Module-workers-orchestration.md`

**Examples:** IceSlide (`shared/.../IceSlide/` + client bootstrap) · Monster (`Monster-Behavior-Component-Architecture`)

## Rules

### Namespace — one feature, one folder

- Organize by **feature**, not technical layer only.
- Folder name = **namespace** — avoids collisions, clear ownership.
- Sibling modules = that feature’s components (**high cohesion**).
- Entry: bootstrap `start()` and/or shared API module.

```text
FeatureName/
  WorkerA.luau
  WorkerB.luau
client/bootstrap/FeatureName.luau   -- thin orchestrator
```

### Module workers — logic in workers, wiring in orchestrator

- **Workers:** one job each (sense / decide / act).
- **Feature orchestrator:** lifecycle, call order, Janitor only — **no business rules**.
- Return plain data from workers (`{ onIce = true }`).

## Feature checklist

1. Name feature namespace folder.
2. Split workers (one job per module).
3. Thin bootstrap orchestrator.
4. Profile/config for variants — not giant `if monsterType`.
5. Second consumer for same worker? → extract to `src/shared/` (`@scope-layer-design`).

## Feature anti-patterns

- God script (detect + rules + movement + UI in one file).
- Feature bootstrap implementing core rules instead of workers.
- Copying generic helpers into every feature forever.

---

# Layer 2 — App startup (single entry)

**Canonical doc:** `Devlog/Feature/Architecture/Startup-Single-Entry-Point.md`  
**Repo:** `src/client/Main.client.luau`, `src/server/Main.server.luau`, `bootstrap/`

## Problems this layer solves

- **Scattered init** — no one knows what starts when.
- **Slow boot** — sequential `start()` sums all waits.
- **Races** — gameplay/UI before ProfileService/remotes ready.
- **Hang on require** — heavy top-level work blocks before any `start()`.
- **Flat 20+ list** — unreadable Main script.

## Rules

### Single entry

- **`Main.client` / `Main.server`** = only app orchestrator.
- Each system = `bootstrap/<Name>.luau` with **`start()`**.
- Main **requires** bootstraps and starts them — **does not** implement feature logic.

### Phased startup (recommended)

```lua
startCore()      -- blocking: ProfileService, remotes, shared registries
startGameplay()  -- parallel: world, battle listeners, movement bootstraps
startUI()        -- parallel: HUD, inventory, card hand world HUD
```

- **Core first** when other modules depend on shared state.
- **Gameplay + UI** parallel inside their phase.

### Parallel spawn (required for independent systems)

```lua
local function spawnAll(modules)
    for _, mod in ipairs(modules) do
        task.spawn(mod.start)
    end
end
```

Do **not** chain `A.start(); B.start(); C.start()` unless B truly depends on A finishing.

### Bootstrap module rules

1. **`start()` may block** — OK if spawned with `task.spawn`.
2. **`require()` must stay light** — defer `WaitForChild` and setup to `start()`.
3. **Short timeouts** on waits (e.g. 5s) — fail fast.
4. **Real dependency?** → await in `startCore()`, then spawn consumers.

### Scaling (`bootstrap/` > ~15 modules)

Optional subfolders: `bootstrap/Core/`, `Gameplay/`, `UI/`, `World/`.

## App checklist (add new system)

1. Create **feature bootstrap** with `start()` (Layer 1).
2. Add **one require + spawn** in correct **phase** in `Main.client` or `Main.server`.
3. If it needs profiles/remotes → **after** `startCore()`, not inside it unless it is core.
4. Keep Main readable — use `spawnAll({ ... })` tables.

## App anti-patterns

- Feature logic inside `Main.client` (belongs in bootstrap + workers).
- Sequential spawn of independent systems.
- Heavy work at bootstrap module top level.
- 100 flat requires with no phases.

---

## Handoffs (other concerns)

| Situation | Use |
|-----------|-----|
| Cross-domain authority (battle/VFX/profile) | `@scope-layer-design` |
| shared vs server module placement | `@shared-vs-server-security` |
| Which repo folder for new file | `@repo-folder-map` |
| Monster profiles + behavior `ctx` | Monster-Behavior-Component-Architecture |
| Janitor / packages | `package-docs` |
| VFX asset tags after remote receive | `@vfx-orchestrator-wiring` |

---

## Output format

```markdown
## Layer 1 — Feature
- Namespace folder: …
- Workers: …
- Feature bootstrap: …

## Layer 2 — App (if adding to Main)
- Phase: core | gameplay | UI
- Main change: require + spawnAll entry

## Share later?
- …
```
