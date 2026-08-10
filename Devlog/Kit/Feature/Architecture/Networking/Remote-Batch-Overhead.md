---
title: "Remote batch overhead (multi-entity networking)"
date: 2026-07-28
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/battle
packages:
  - networker
related:
  - "[[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]]"
  - "[[Kit/Feature/Architecture/Networking/Server-Client-Relation]]"
  - "[[Kit/Feature/Architecture/Networking/Client-Server-State-Remote]]"
  - "[[Kit/Guideline/Guideline-Skills-Registry]]"
  - "[[Kit/Tooling/package-docs/networker]]"
---

# Remote batch overhead (multi-entity networking)

> **Agents:** `@remote-batch-overhead` — decision tree + checklist; pair **`@remote-networking`**.  
> **Skill deep ref:** `.cursor/skills/kit/architecture/remote-batch-overhead/reference.md`

Practical rules when a feature has **many units or many hits** (swarms, AoE, staggered combat) and you need remotes without burning bandwidth or killing responsiveness.

---

## The analogy

100 zombies do **not** mean 100 phone lines.

| Approach | Verdict |
|----------|---------|
| One RemoteEvent **per zombie** | Worst overhead |
| One channel, **one Fire per zombie** every tick | Still expensive (header × N) |
| One channel, **packed rows** per resolve / tick | Default |
| Wait to “fill a chunk” before firing hits | Causes visual lag — avoid |

---

## What “batch” means (and what it does not)

**Good batching = same-resolve / same-frame pack**

- Grenade finishes resolving → already have 20 victims → **one** fire with 20 rows.
- Laser Heartbeat step hits 5 → one fire with those 5.
- Bullet + grenade land in the **same** server step → one fire with mixed `source` tags is fine.

**Bad batching = hold across time**

- Bullet hits now, but wait 50–100 ms hoping a grenade also happens → players feel delayed HP/FX.
- Sparse events stay sparse: fire a **1-row** payload immediately.

Different causes (bullet / grenade / laser) are **payload fields**, not reasons for separate RemoteEvent instances. Split channels only by **reliability class** (must-land vs lossy stream).

---

## Channel recipe

| Need | Channel |
|------|---------|
| HP, death, spawn, rewards | `RemoteEvent` (reliable), packed row array |
| High-rate pose / non-critical FX | `UnreliableRemoteEvent`, compact encoding |
| Taxonomy of weapons/abilities | Field on the row (`source`), not a new remote |

Repo chokepoint: register in `src/server/Remotes/init.luau` — see [[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]] and `@remote-networking`.

### Example row list (one fire)

```lua
{
	{ id = 7, hp = 40, dead = false, source = "Bullet" },
	{ id = 12, hp = 0, dead = true, source = "Grenade" },
	{ id = 15, hp = 22, dead = false, source = "Laser" },
}
```

---

## Unreliable size limit (why you sometimes chunk)

Official Unreliable behavior: payloads **over ~1000 bytes are dropped** (Studio logs overflow). Encoding/compression can make pre-fire size hard to guess — if you often hit the limit, prefer reliable for that message, or **split into size-safe chunks on the same remote**.

Chunking policy:

1. Prefer **one packed fire** when it fits.
2. Slice only for the hard limit (or a huge reliable blob that would stutter the pipe).
3. Never invent delay just to make chunks “full.”

Also respect shared remote rate pressure — many tiny fires lose to fewer packed fires.

---

## Responsiveness

```
Local FX (muzzle / boom / beam)     → immediate on client
Server validate + apply damage      → packed reliable push
Client applies HP/death by entity id → correct prediction if needed
```

Sharing one remote does **not** add lag. **Waiting to batch** does. Same-frame packing does not.

---

## Development checklist (feature process)

When building or reviewing a multi-entity / multi-hit feature:

```
- [ ] One (or few) remotes — not per entity / per weapon
- [ ] Row schema with id + deltas + optional source
- [ ] Pack coincident hits in the same resolve
- [ ] Fire on resolve (no artificial hold)
- [ ] Reliable vs Unreliable chosen by must-land vs lossy
- [ ] Unreliable: size/chunk plan under ~1000 bytes
- [ ] Compact ids/buffers for hot streams
- [ ] Remotes/init entry + server validation (@remote-networking, @shared-vs-server-security)
```

---

## See also

- Skill: `@remote-batch-overhead`
- [[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]] — typed remotes, fire vs invoke
- [[Kit/Feature/Architecture/Networking/Client-Server-State-Remote]] — client-detected intent
- [[Kit/Feature/Architecture/Networking/Server-Client-Relation]] — push / replication basics
- [[Kit/Feature/Architecture/Multiplace-And-Scale/Horde-Path-Sharing]] — swarm path compute / shared paths (not remotes)
- `@vfx-broadcast` — who receives combat/VFX witnesses
- Roblox docs: [UnreliableRemoteEvent](https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEvent)
