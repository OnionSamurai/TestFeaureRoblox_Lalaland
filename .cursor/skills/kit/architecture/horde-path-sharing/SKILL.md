---
name: horde-path-sharing
description: >-
  [Luau][Roblox][AI] Horde / swarm pursuit — spatial target partition, shared paths, path budget,
  leader-follower reuse, local separation; optional flow field when packs are dense. Use when many
  NPCs chase few players (zombies, minions, swarm AI), PathfindingService cost spikes, nearest-player
  retarget, corridor/group path reuse, or "don't pathfind per agent." Canonical doc:
  Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Horde-Path-Sharing.md. Pair @feature-module-packing for folder layout,
  @remote-batch-overhead for swarm remotes (not path compute). NOT for single-agent pathfinding or
  combat remote packing alone.
disable-model-invocation: true
---

# Horde path sharing

For **many agents → few goals** (e.g. 100 zombies → players): **do not** nearest+pathfind per agent every frame.

**Canonical doc:** `Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Horde-Path-Sharing.md`  
**Module APIs / budgets:** [reference.md](reference.md)  
**Folder packing:** `@feature-module-packing`  
**Swarm network (separate concern):** `@remote-batch-overhead`

---

## Decision tree (use this first)

```
Many NPCs chase few players / shared destinations?
│
├─ Nearest target every frame × all agents?
│     → NO — spatial grid + staggered retarget
│
├─ PathfindingService / nav query per agent?
│     → NO — pathfind for packs / corridors only
│
├─ Agents share same target + nearby cells?
│     → SharedPathPool: leaders compute, followers reuse + offset
│
├─ Dense pack, open-ish map, one player magnet?
│     → Consider per-goal flow field (upgrade path)
│
└─ Agent stuck / off shared route?
      → Rare personal repath OR rejoin nearest pack path
```

---

## Two costs (keep separate)

| Cost | Symptom | Fix |
|------|---------|-----|
| **Targeting** | “Who is nearest?” | `TargetPartition` grid + staggered retarget |
| **Pathing** | PathfindingService / nav spikes | `SharedPathPool` + `PathBudgetQueue` |

With few players, targeting is usually cheap; **path compute** is the killer.

---

## Core rules

| Rule | Do | Don't |
|------|----|-------|
| **Partition** | Grid cells for player/agent buckets | All-vs-all every Heartbeat |
| **Retarget** | Stagger (agent `i` on tick `i % N`) | Retarget all 100 same frame |
| **Path owners** | Leaders / packs only | One ComputeAsync per zombie |
| **Reuse** | Followers use pack waypoints + lateral offset | Conga-line clone with zero offset forever |
| **Budget** | Hard cap path computes / second | Unbounded PathfindingService |
| **Local motion** | Steer to waypoint + separation | Full repath when merely crowded |
| **Authority** | Server owns target + path assign | Client-authored chase paths |

---

## Module map (ship this shape)

| Module | Job |
|--------|-----|
| `TargetPartition` | Spatial hash; nearest / cell players |
| `PursuitPackIndex` | Group agents by `(targetId, corridorKey)` |
| `SharedPathPool` | Cache waypoints per pack; invalidate on age / goal move |
| `PathBudgetQueue` | Rate-limit ComputeAsync / leader requests |
| `LocalSteer` | Follow waypoints + neighbor separation + stuck detect |
| Feature bootstrap | Wire Heartbeat / Janitor; no path math inline |

Detail + suggested APIs: [reference.md](reference.md) · narrative: canonical Devlog.

---

## Implementation checklist

```
Horde path sharing:
- [ ] 1 — TargetPartition cell size chosen; players + agents register
- [ ] 2 — Staggered retarget interval (not every frame for all)
- [ ] 3 — Pack key = (targetPlayer, coarse cell/corridor)
- [ ] 4 — SharedPathPool + leader election / promote on death-stuck
- [ ] 5 — PathBudgetQueue hard cap (document K / sec)
- [ ] 6 — LocalSteer: waypoints + separation; personal repath rare
- [ ] 7 — Server authority; Janitor on agent/pack lifecycle
- [ ] 8 — If shipping swarm poses/HP: @remote-batch-overhead (separate)
```

---

## Anti-patterns

- 100× `Path:ComputeAsync` to the same player each second
- Nearest-player scan of all players × all agents every frame without need
- Sharing one path with **zero** separation (stack / flicker)
- Holding agents still while the budget queue drains with no local chase fallback
- Mixing **path compute** design with **remote fire** design in one module (split; use `@remote-batch-overhead` for nets)

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Feature folder / workers / bootstrap | `@feature-module-packing` |
| Swarm remotes, packed HP/pose | `@remote-batch-overhead` |
| Remotes/init, validate | `@remote-networking` |
| Server truth / exploit | `@shared-vs-server-security`, `@exploit-checklist` |

---

## Output format

When designing or reviewing horde pursuit:

```markdown
## Horde path plan
- Partition: cell size … / retarget …s staggered
- Pack key: (target, corridor …)
- Path owners: leaders only; budget K/s = …
- Followers: shared waypoints + separation [yes]
- Stuck policy: rejoin pack | rare personal repath
- Upgrade trigger for flow field: [when …]
- Network (if any): @remote-batch-overhead [yes/no]

## Modules
- TargetPartition / PursuitPackIndex / SharedPathPool / PathBudgetQueue / LocalSteer
```

---

## Invoke

`@horde-path-sharing` when zombies/minions/swarm chase players, PathfindingService cost, shared paths, spatial chase partition, or flow-field upgrade questions appear.
