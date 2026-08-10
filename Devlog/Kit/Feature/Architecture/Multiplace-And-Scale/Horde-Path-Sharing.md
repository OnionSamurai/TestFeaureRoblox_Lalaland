---
title: "Horde path sharing (swarm pursuit modules)"
date: 2026-07-28
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/battle
related:
  - "[[Kit/Feature/Architecture/Networking/Remote-Batch-Overhead]]"
  - "[[Kit/Feature/Architecture/Bootstrap-And-Layout/Module-workers-orchestration]]"
  - "[[Kit/Feature/Architecture/Bootstrap-And-Layout/Namespace-Scripting-hierarchy]]"
  - "[[Kit/Guideline/Guideline-Skills-Registry]]"
---

# Horde path sharing (swarm pursuit modules)

> **Agents:** `@horde-path-sharing` — decision tree + checklist.  
> **Module APIs / budgets:** `.cursor/skills/kit/architecture/horde-path-sharing/reference.md`  
> **Folder layout:** `@feature-module-packing` · [[Kit/Feature/Architecture/Bootstrap-And-Layout/Module-workers-orchestration]]  
> **Swarm remotes (HP/pose), not path compute:** [[Kit/Feature/Architecture/Networking/Remote-Batch-Overhead]] · `@remote-batch-overhead`

Design for **many NPCs chasing few players** (zombie horde, minion swarm): cut PathfindingService cost by **sharing paths**, and cut “who do I chase?” work with a **spatial partition**.

---

## The problem in one picture

```text
Bad:  100 zombies × nearest player × Path:ComputeAsync   → CPU spike
Good: partition → packs → few leader paths → everyone steers locally
```

| Cost | What people fear | What usually hurts |
|------|------------------|--------------------|
| Nearest player | “Lots of math” | Cheap if player count is small; still **stagger** + grid |
| Pathfinding | Shared nav / ComputeAsync | **Dominant** — never do per-zombie path every tick |

The useful tip from crowd/AI talks: **reuse a path another zombie already paid for**, then add local offset/separation so it still looks like a horde.

---

## Split targeting vs pathing

### Targeting → `TargetPartition`

- World grid (start **16–32 stud** cells).
- Players occupy cells; agents query neighborhood for nearest / assigned player.
- Retarget on an interval (**~0.25–0.5s**), **staggered** by agent id — not all 100 on the same frame.

### Pathing → pack share + budget

- Group agents by **`(targetPlayer, coarse cell / corridor)`**.
- Only **leaders** enqueue path computes.
- **Followers** read the same waypoint list + lateral offset + separation.
- **`PathBudgetQueue`** hard-caps computes per second; while waiting, cheap seek toward player / packmates.

### Local motion → `LocalSteer`

Most frames: next waypoint + separation + stuck check.  
PathfindingService stays out of the hot loop.

---

## Module docs (responsibilities)

These are the **intended workers** for a pursuit feature. Names can match your feature folder; keep the jobs.

### `TargetPartition`

Spatial hash for players (and optionally agents).

- `updatePlayers` / `nearestPlayer` / `playersNear` / `agentsInCell`
- Not responsible for PathfindingService or movement

### `PursuitPackIndex`

Assigns `agentId → packId`, tracks **leader**, promotes on death/stuck.

- Pack key stable enough that neighbors share one path
- Does not compute paths itself

### `SharedPathPool`

Caches `{ waypoints, goal snapshot, createdAt }` per pack.

- `get` / `set` / `invalidate` / `needsRefresh`
- Invalidate on age, goal moved far, or blocked leader

### `PathBudgetQueue`

Rate-limits path work (`enqueue` + `pump`, `maxPerSecond`).

- Deduplicate per pack
- Starting budgets: ~8–12/s at ~100 agents — tune with MicroProfiler; prefer more sharing over raising K

### `LocalSteer`

Per-frame desired velocity from waypoints + neighbors; reports `stuck`.

- No PathfindingService
- Fallback seek when path not ready yet

### Feature bootstrap

Thin orchestrator: Heartbeat, Janitor, call order. **No** nearest/path math inline — see [[Kit/Feature/Architecture/Bootstrap-And-Layout/Module-workers-orchestration]].

Full API sketches and placement tree: `.cursor/skills/kit/architecture/horde-path-sharing/reference.md`.

---

## Control loop (server)

```text
staggered retarget:
  agent.target = TargetPartition:nearestPlayer(pos)

each step:
  packId = PursuitPackIndex:assign(agent, target, pos)
  path = SharedPathPool:get(packId)
  if needsRefresh → PathBudgetQueue:enqueue(leader request)
  LocalSteer:step(waypoints or goalFallback, neighbors)

PathBudgetQueue:pump(dt)
  → ComputeAsync for next requests under cap
  → SharedPathPool:set(packId, waypoints)
```

**Authority:** server owns target assign and path cache. Clients may smooth visuals; they do not author chase paths.

---

## When to upgrade to a flow field

Stay on **shared waypoints** first. Move to a **per-player flow field** (direction per cell) when:

- Packs stay large and always pull to the same goal
- Even with sharing, leader path churn dominates MicroProfiler
- Map is open enough that a grid field beats many corridor paths

Flow field still uses `TargetPartition` for assignment; it replaces waypoint share for steering samples.

---

## Relation to remote batching

| Concern | Doc / skill |
|---------|-------------|
| Who to chase + how to walk without 100 pathfinds | **This note** · `@horde-path-sharing` |
| How to replicate many HP/pose updates without 100 remotes | [[Kit/Feature/Architecture/Networking/Remote-Batch-Overhead]] · `@remote-batch-overhead` |

Do not merge path-pool logic and remote packing into one god module.

---

## Development checklist

```
- [ ] TargetPartition cell size + staggered retarget
- [ ] Pack key (target + corridor/cell) + leader promote
- [ ] SharedPathPool invalidate rules
- [ ] PathBudgetQueue hard cap documented
- [ ] LocalSteer separation + stuck → refresh/rejoin
- [ ] Bootstrap + Janitor only in orchestrator
- [ ] Server authority for target/path
- [ ] If swarm net sync: Remote-Batch-Overhead separately
```

---

## See also

- Skill: `@horde-path-sharing`
- [[Kit/Feature/Architecture/Networking/Remote-Batch-Overhead]] — multi-entity remotes
- [[Kit/Feature/Architecture/Bootstrap-And-Layout/Module-workers-orchestration]] — thin orchestrator / workers
- [[Kit/Feature/Architecture/Bootstrap-And-Layout/Namespace-Scripting-hierarchy]] — feature folders
- `@feature-module-packing` — packing checklist
