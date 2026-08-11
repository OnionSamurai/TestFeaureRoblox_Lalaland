# Horde path sharing — module reference

Companion to `@horde-path-sharing`. Read when implementing or reviewing module APIs, budgets, or pack keys. Canonical narrative: `Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Horde-Path-Sharing.md`.

Suggested placement (adjust to feature name via `@feature-module-packing`):

```text
src/server/<HordeOrPursuit>/
  TargetPartition.luau
  PursuitPackIndex.luau
  SharedPathPool.luau
  PathBudgetQueue.luau
  LocalSteer.luau
  bootstrap/<Feature>.luau          -- thin wiring only

src/shared/<HordeOrPursuit>/        -- optional pure helpers
  PackKey.luau                      -- hash (targetId, cellX, cellZ)
  SteerMath.luau                    -- separation / offset (no PathfindingService)
```

**Do not** put PathfindingService calls in `shared/` if that would let clients author paths — server owns compute. Pure math/helpers may live in shared.

---

## TargetPartition

**Job:** cheap “who is near / which player owns this cell,” not full AI.

### Suggested API

```lua
export type CellCoord = { x: number, z: number }

export type TargetPartition = {
	setCellSize: (self: TargetPartition, studs: number) -> (),
	-- Rebuild or update player occupancy (call on interval / move threshold)
	updatePlayers: (self: TargetPartition, players: { Player }) -> (),
	-- Optional: register agent positions for neighbor queries
	updateAgents: (self: TargetPartition, agents: { { id: number, position: Vector3 } }) -> (),
	worldToCell: (self: TargetPartition, position: Vector3) -> CellCoord,
	-- Prefer cell + Moore neighborhood; fall back to all players if empty
	nearestPlayer: (self: TargetPartition, position: Vector3) -> Player?,
	playersNear: (self: TargetPartition, position: Vector3, radiusCells: number) -> { Player },
	agentsInCell: (self: TargetPartition, cell: CellCoord) -> { number }, -- agent ids
}
```

### Defaults / habits

| Knob | Starting point | Notes |
|------|----------------|-------|
| Cell size | 16–32 studs | Larger = fewer cells, coarser packs |
| Player update | every 0.1–0.2s or move > N studs | Not every Heartbeat unless needed |
| Agent retarget | 0.25–0.5s, staggered | `if (tickIndex + agentId) % stride ~= 0 then skip` |

---

## PursuitPackIndex

**Job:** map agents → packs so path compute is per group, not per body.

### Pack key

```lua
-- corridorKey = coarse cell of agent OR of path start; keep stable while in chase
packKey = string.format("%d:%d:%d", targetUserId, cellX, cellZ)
-- or: targetUserId + hashed corridor id from SharedPathPool
```

### Suggested API

```lua
export type PackId = string

export type PursuitPackIndex = {
	assign: (self: PursuitPackIndex, agentId: number, targetUserId: number, position: Vector3) -> PackId,
	getPack: (self: PursuitPackIndex, packId: PackId) -> { agentIds: { number }, targetUserId: number, leaderId: number? },
	setLeader: (self: PursuitPackIndex, packId: PackId, agentId: number) -> (),
	promoteLeader: (self: PursuitPackIndex, packId: PackId) -> number?, -- next living agent
	removeAgent: (self: PursuitPackIndex, agentId: number) -> (),
}
```

Leader rules:

1. Prefer existing leader if alive and not stuck.
2. Else nearest agent to player, or first in pack list.
3. On leader death / despawn → `promoteLeader`.

---

## SharedPathPool

**Job:** cache waypoint lists keyed by pack (or by `(target, corridor)`); followers read, leaders write after compute.

### Suggested API

```lua
export type SharedPath = {
	waypoints: { Vector3 },
	targetUserId: number,
	createdAt: number,
	goalPosition: Vector3, -- snapshot used for compute
}

export type SharedPathPool = {
	get: (self: SharedPathPool, packId: PackId) -> SharedPath?,
	set: (self: SharedPathPool, packId: PackId, path: SharedPath) -> (),
	invalidate: (self: SharedPathPool, packId: PackId) -> (),
	-- true if goal moved far, path aged out, or empty
	needsRefresh: (self: SharedPathPool, packId: PackId, goalPosition: Vector3, now: number) -> boolean,
}
```

### Invalidation

Refresh when any of:

- Path age > `T` (e.g. 1–2s for mobile players)
- Goal moved > `D` studs from `goalPosition`
- Leader reports blocked / path exhausted early
- Pack target changed

---

## PathBudgetQueue

**Job:** hard cap PathfindingService (or custom nav) work.

### Suggested API

```lua
export type PathRequest = {
	packId: PackId,
	start: Vector3,
	goal: Vector3,
	agentId: number, -- leader
	priority: number, -- higher = sooner (player-visible packs first)
}

export type PathBudgetQueue = {
	enqueue: (self: PathBudgetQueue, request: PathRequest) -> (),
	-- Call once per Heartbeat / fixed step; runs ≤ maxPerSecond amortized
	pump: (self: PathBudgetQueue, dt: number) -> (),
	setMaxPerSecond: (self: PathBudgetQueue, k: number) -> (),
}
```

### Budget guidance

| Horde size | Starting `maxPerSecond` | Notes |
|------------|-------------------------|--------|
| ~50 | 5–8 | Tune in Studio MicroProfiler |
| ~100 | 8–12 | Prefer pack reuse over raising K |
| ~200+ | Prefer flow field / coarser packs | Don't linear-scale ComputeAsync |

Deduplicate: if pack already queued, keep highest priority / freshest goal only.

While waiting: `LocalSteer` still moves toward last known goal or packmates (cheap chase), not freeze.

---

## LocalSteer

**Job:** per-frame cheap motion; never calls PathfindingService.

### Suggested API

```lua
export type SteerInput = {
	position: Vector3,
	waypoints: { Vector3 }?,
	goalFallback: Vector3?, -- player pos or pack centroid
	neighborOffsets: { Vector3 }, -- from TargetPartition agentsInCell / radius
}

export type SteerOutput = {
	desiredVelocity: Vector3,
	waypointIndex: number,
	stuck: boolean,
}

export type LocalSteer = {
	step: (self: LocalSteer, agentId: number, input: SteerInput, dt: number) -> SteerOutput,
}
```

### Behavior order

1. Advance along shared waypoints (skip reached).
2. If no path yet → seek `goalFallback` (direct / simple slide).
3. Add separation from `neighborOffsets` (cap magnitude).
4. Stuck if little progress for `stuckTime` → signal pack for refresh or rare personal repath.

Lateral offset: hash `agentId` into a small sideways bias so shared paths don't stack.

---

## Optional upgrade — FlowField (per goal)

When packs stay huge and corridors congest:

| Piece | Role |
|-------|------|
| `FlowFieldBuilder` | Dilate cost from player (or goal cell); store best direction per cell |
| Sample | Each agent reads direction at its cell; `LocalSteer` uses that instead of waypoints |

Still use `TargetPartition` for target assign and `PathBudgetQueue` if builders are expensive. Prefer waypoints+share first; flow field when MicroProfiler says path/share still hurts.

---

## Lifecycle / Janitor

| Resource | Cleanup |
|----------|---------|
| Heartbeat / Stepped | `janitor:Add(conn, "Disconnect")` |
| Per-agent records | Remove on death; pack promote |
| Path objects / agent params | Destroy with Janitor if Instance-backed |
| Budget queue entries | Drop when pack empty |

Feature bootstrap owns one Janitor (or per-wave); workers stay free of global connections.

---

## Test / mocktest notes

- Prove: 100 agents, 2 players, path computes stay under budget while chase still looks alive.
- Toggle: disable share → expect compute spike (debug only).
- Pair swarm *replication* tests with `@remote-batch-overhead`, not this module set.
