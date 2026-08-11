---
name: remote-batch-overhead
description: >-
  [Luau][Roblox][Networking] Multi-entity remote batching — one channel, packed payloads, same-frame coalesce,
  Unreliable ~1000-byte chunk limit, no wait-to-fill. Use when many units fire at once (zombies, AoE hits,
  swarm sync), designing FireAllClients/FireClient spam, UnreliableRemoteEvent streams, bullet/grenade/laser
  multi-target results, or network overhead from per-entity remotes. Canonical doc:
  Devlog/Kit/Feature/Architecture/Networking/Remote-Batch-Overhead.md. Pair @remote-networking. NOT for MessagingService
  (@cross-server-messaging) or VFX who-receives defaults (@vfx-broadcast).
disable-model-invocation: true
---

# Remote batch overhead

For features where **many things happen at once** (or stagger over time): minimize **remote fire count** and **payload waste**, not “open a remote per entity / per damage type.”

**Canonical doc:** `Devlog/Kit/Feature/Architecture/Networking/Remote-Batch-Overhead.md`  
**Deep limits / recipes:** [reference.md](reference.md)  
**Base remotes:** `@remote-networking`

---

## Decision tree (use this first)

```
Many entities / many hits need client updates?
│
├─ Per-entity RemoteEvent instance? → NO (never)
├─ Separate remotes per cause (bullet vs grenade vs laser)? → NO
│     Causes are payload fields (source), not channels
│
├─ Hits in the SAME server resolve / Heartbeat?
│     → ONE fire, pack all rows in that resolve (free batch)
│
├─ Hits at DIFFERENT times?
│     → Fire immediately when each resolve finishes
│     → Do NOT hold to “fill a chunk” (that adds visual lag)
│
├─ High-frequency motion / FX (lossy OK)?
│     → UnreliableRemoteEvent + compact buffer
│     → Chunk only if payload > ~1000 bytes (dropped if over)
│
└─ Must land (HP, death, rewards, spawn)?
      → Reliable RemoteEvent, packed array of rows
```

---

## Core rules

| Rule | Do | Don't |
|------|----|-------|
| **Channels** | One remote (or reliable + unreliable pair by *reliability class*) | One remote per zombie / per weapon type |
| **Batch window** | Pack whoever is already in this resolve/frame | Wait N ms to fill a bigger chunk |
| **Sparse hit** | Fire length-1 array now | Buffer lonely hits “for later” |
| **AoE / multi** | One fire with N rows | N fires for N victims |
| **Size (Unreliable)** | Compact encode; split into size-safe chunks | Fat tables that silently drop |
| **Feel** | Local VFX immediate; server confirms HP/death | Wait on remote before any impact FX |

---

## Implementation checklist

```
Remote batch:
- [ ] 1 — One Remotes/init channel (or reliable + unreliable pair)
- [ ] 2 — Row schema: id + delta fields + optional source tag
- [ ] 3 — Pack coincident targets in the same resolve
- [ ] 4 — Fire on resolve (no artificial hold)
- [ ] 5 — Choose reliable vs unreliable by must-land vs lossy stream
- [ ] 6 — If Unreliable: estimate bytes; chunk under ~1000 if needed
- [ ] 7 — Prefer short IDs / buffer over Instance refs + string-key bloat
- [ ] 8 — Client applies by id; tolerate missing unreliable frames
```

### Minimal payload shape

```lua
-- One fire = many rows (same or different sources OK)
{
	{ id = 7, hp = 40, dead = false, source = "Bullet" },
	{ id = 12, hp = 0, dead = true, source = "Grenade" },
}
```

Register in `src/server/Remotes/init.luau` (`@remote-networking`).

---

## Anti-patterns

- `Zombie1Update`, `Zombie2Update`, … RemoteEvent instances
- `FireClient` once per victim inside an AoE loop when one packed fire would do
- Holding combat results “until the batch is full”
- Unreliable for death/rewards (can drop); reliable for every pose tick (queues under load)
- Confusing **same-frame coalesce** (good) with **time-delayed batching** (bad for feedback)

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Remote direction, validate, Remotes/init | `@remote-networking` |
| Who gets VFX witnesses | `@vfx-broadcast` |
| Server authority / exploit | `@shared-vs-server-security`, `@exploit-checklist` |
| Cross-server (not remotes) | `@cross-server-messaging` |
| Horde chase path compute / shared paths | `@horde-path-sharing` |

---

## Output format

When designing or reviewing a multi-entity remote:

```markdown
## Remote batch plan
- Channel(s): reliable … / unreliable …
- Row schema: …
- Coalesce: same-resolve pack [yes/no]
- Fire timing: on-resolve (no hold) [yes]
- Chunk policy: none | Unreliable size-split (max bytes …)
- Client: local FX immediate? server HP/death?

## Remotes/init
- name(s): …
```

---

## Invoke

`@remote-batch-overhead` when swarm sync, AoE multi-hit, many simultaneous updates, or Unreliable size/chunk questions appear.
