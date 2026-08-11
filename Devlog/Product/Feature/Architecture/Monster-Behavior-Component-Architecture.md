---
title: "Monster Behavior Component Architecture"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/architecture
  - game/monster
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
> **Why:** **`MonsterRuntime`** lifecycle.

Index: **`[[Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Tooling/package-docs/janitor]] · index: [[Tooling/package-docs/PACKAGES_OVERVIEW]]
# Monster Behavior Component Architecture

## Purpose

This guideline defines how monster actions should be organized for:

- human readability
- easy AI tokenization/context windows
- parallel feature development
- low coupling between movement, targeting, and battle logic

Core rule: **one behavior = one script module**.

---

## Design Principles

1. **Single Responsibility**
   - Each behavior module owns one action domain only.
   - Example: patrol movement is not allowed to also run target selection.

2. **Composition Over Monolith**
   - Monsters are assembled from small behavior modules through profile data.
   - Avoid giant `if monsterType == ...` scripts.

3. **Data-Driven Runtime**
   - Profiles select enabled behaviors and tuning values.
   - Code should not hardcode per-monster special cases when profile data can express them.

4. **Server Authoritative**
   - Behavior decisions that affect combat state are made on server.
   - Client mirrors state for presentation only.

5. **Lifecycle Safety**
   - Every monster runtime must use Janitor cleanup for connections/tasks/instances.

---

## Suggested Folder Layout

```text
src/server/MonsterAI/
  MonsterRuntime.luau
  Drivers/
    HumanoidMoveDriver.luau
    SpriteFacingDriver.luau
    MeshFacingDriver.luau
  Behaviors/
    FanPortalWander.luau
    EngageByRadius.luau
    SelectTargetNearest.luau
    SelectTargetThreatWeighted.luau
    SummonAdds.luau
    FreezeDuringSession.luau
    ReturnToHome.luau
  Profiles/
    wolf_profile.luau
    zone_guard_profile.luau
```

Use this as a baseline. Paths can be adjusted to existing namespace conventions.

> **Agents:** Base pattern `@feature-module-packing`; this doc adds monster profiles, behavior `ctx`, and encounter session rules.

---

## Module Contract (Behavior Interface)

Each behavior module should expose:

- `start(ctx)` (optional setup)
- `update(ctx, dt)` (main behavior step)
- `stop(ctx)` (cleanup hook)

Where `ctx` is runtime context for one monster instance.

Minimal `ctx` expectations:

- immutable references:
  - `monsterId`
  - `hostInstance`
  - `zoneId`
  - `profile`
- mutable blackboard:
  - shared per-monster scratch state
- services/utils:
  - scheduler/time
  - lookup helpers
  - event emitters
- lifecycle:
  - `janitor`

---

## Runtime Orchestrator Responsibilities

`MonsterRuntime` should:

1. Resolve profile by monster id/type.
2. Instantiate behavior list in deterministic order.
3. Call behavior lifecycle hooks.
4. Handle errors per behavior (isolate failures when possible).
5. Provide shared blackboard + utilities.
6. Destroy runtime cleanly with Janitor.

Do not move business rules into orchestrator if they belong to specific behavior modules.

---

## Behavior Categories

Recommended split:

1. **Sense**
   - discover nearby players/encounters
2. **Decide**
   - choose target/session/slot participation
3. **Act**
   - movement, facing, summon, attack trigger
4. **Resolve**
   - cooldowns, resets, returns to home

Order should be deterministic for predictable debugging and replication.

---

## Drivers vs Behaviors

Separate locomotion/facing implementation from behavior decisions:

- **Behavior** says "move to random patrol point."
- **Driver** executes that request for specific representation:
  - humanoid rig
  - mesh-only actor
  - sprite-sheet actor

This allows future rendering swaps without rewriting combat behavior.

---

## Profile Example (Data-Driven Composition)

Profile should define:

- enabled behaviors list
- movement/facing driver
- tuning params

Example fields:

- `behaviors = { "EngageByRadius", "SelectTargetNearest", "FreezeDuringSession" }`
- `movementDriver = "humanoid"`
- `patrolRadius = 8`
- `engageDistance = 14`
- `slotCost = 1`

**Totem pack overworld (current):** ambient motion is **`FanPortalWander`** (fan-local portal tweens), not whole-zone patrol. Between encounters the runtime may still use other profile-driven behaviors later; do not assume world-static for shipping totem mobs.

- omit any future full-zone `Patrol*` behavior unless design explicitly adds it

---

## Session Interaction Rules

Behavior modules must respect encounter/session authority:

- if monster is in active session, ambient patrol/chase behaviors pause
- joining logic is slot/budget constrained
- no module should silently override encounter lock state

Keep world "alive" while preserving combat readability.

---

## Performance Rules

1. Avoid per-frame expensive scans.
2. Use staggered scheduler for sensing/decision updates.
3. Apply distance LOD:
   - near players: full behavior
   - far players: reduced updates/idle only
4. Cap:
   - active monsters per zone
   - summon adds per encounter
   - target recalculation frequency

The architecture should scale by budget, not by uncontrolled loops.

---

## Debuggability

Each behavior should emit concise traceable events in debug mode:

- behavior name
- decision output
- state transitions

Do not log high-volume spam in production mode.

---

## Migration Guidance

When replacing monolithic monster AI:

1. **Shipping totem packs:** `FanPortalWander` (fan-slot-local 5–10 stud tweens) lives under `src/server/Battle/Behaviors/`; world engage proximity lives in **`EngageByRadius`** (`src/server/Battle/Behaviors/EngageByRadius.luau`); session start fan easing + nearest-slot assignment lives in **`BattleNetwork`** (`computeEngageMonsterSlotLayout` / `beginEngageMonsterSlotLayout`). See **`Devlog/Feature/CoreLog/Zone-Totem-spawn-responsibility.md`** for portal + re-engage truth table.
2. Continue extracting target pick / threat into dedicated modules as the monolith splits.
3. Extract target choice into `SelectTargetNearest`.
4. Keep existing battle start gateway unchanged until behavior extraction stabilizes.

Migrate incrementally; preserve game loop correctness at each step.
