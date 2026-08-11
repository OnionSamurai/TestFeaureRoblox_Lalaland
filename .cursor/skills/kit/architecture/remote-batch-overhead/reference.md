# Remote batch overhead — reference

Companion to `@remote-batch-overhead`. Read when sizing Unreliable payloads, choosing compact encodings, or reviewing swarm/AoE network plans.

---

## Overhead model (mental math)

| Pattern | Envelope cost | Typical use |
|---------|---------------|-------------|
| N RemoteEvent **instances** | Worst (replication + wiring) | Never for per-entity |
| 1 remote × N `Fire*` | Pays header per fire | Sparse unrelated events OK |
| 1 remote × 1 packed fire | One header, N rows | AoE, swarm tick, multi-hit |

Prefer reducing **fire count** first, then **bytes per fire**.

Shared client→server rate pressure (~500 fires/s class limits across remotes of the same type) makes tiny per-entity fires dangerous at scale.

---

## Reliable vs Unreliable

| | `RemoteEvent` | `UnreliableRemoteEvent` |
|--|---------------|-------------------------|
| Delivery | Guaranteed (queues under congestion) | May drop / reorder |
| Hard size | No ~1000-byte drop rule | Official: **> ~1000 bytes → dropped** (Studio warns) |
| Fit | HP, death, spawn, rewards, must-land snapshots | High-rate pose / FX sparks |
| Chunk | Rarely for size; split if blob is huge for bandwidth | **Yes** when encoded payload nears limit |

Split remotes by **reliability class**, not by weapon/ability name.

---

## When to pack vs when to fire alone

| Situation | Action |
|-----------|--------|
| Single bullet, one target | Fire now with 1-row array |
| Grenade resolves 20 hits in one function | One fire, 20 rows |
| Laser tick hits 5 this Heartbeat | One fire, 5 rows |
| Bullet then grenade 300 ms later | Two fires (do not wait) |
| Unreliable pose for 100 units > 1000 bytes | Chunk into size-safe slices on **same** remote |
| Artificial “wait 50 ms to batch more” | Reject for hit feedback |

**Same-frame / same-resolve coalesce does not add delay.** Holding across time does.

---

## Encoding tips (stay under Unreliable limit)

Prefer:

- Numeric entity ids (`u16` / `u32`) over Instance references
- Quantized positions / deltas over full `Vector3` + string keys per field
- `buffer` payloads when streaming often
- Flat arrays of rows over deeply nested tables

Avoid in hot paths:

- Long string keys repeated per row (`positionX`, `healthPoints`, …)
- Sending full catalogs or unused fields every tick
- Per-zombie Instance args when an id map already exists on client

If unsure of size: measure in Studio; Unreliable oversize is **dropped**, not queued.

---

## Responsiveness pattern

```
Client input / local FX  →  immediate (muzzle, explosion flash, beam)
Server validate + apply  →  packed CombatHitResult (reliable)
Client OnClientEvent     →  apply HP/death by id; correct if prediction drifted
```

Optional second channel:

- Unreliable: impact sparks / non-critical pose
- Reliable: HP / dead / loot

---

## Worked sketch — 100 zombies

**Bad**

- 100 remotes, or 100 `FireClient` per tick, or per-weapon remotes only for taxonomy

**Good**

1. `ZombiePose` (Unreliable): each tick, pack dirty zombies; chunk if > ~1000 bytes  
2. `ZombieCombat` (Reliable): on hit resolve, pack `{id, hp, dead, source}` rows  
3. Sources (`Bullet` / `Grenade` / `Laser`) are fields on rows

---

## Review greps (optional)

```
FireClient
FireAllClients
FireServer
UnreliableRemoteEvent
Instance.new\("RemoteEvent"
```

Flags: loops that fire once per entity when packing is possible; new remotes named after single units.

---

## See also

- Skill: `@remote-batch-overhead`
- `@remote-networking` — channel direction and Remotes/init
- Doc: `Devlog/Kit/Feature/Architecture/Networking/Remote-Batch-Overhead.md`
- Roblox: [UnreliableRemoteEvent](https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEvent) (payload drop + rate notes)
