---
title: "VFXReaction Devlog"
date: 2026-05-05
feature_area: vfx
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/vfx
  - game/vfx-client
  - game/battle
packages:
  - janitor
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Client reaction wiring.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

# VFXReaction Devlog

> Purpose: define how `SkillManager`, `StateManager`, `VfxManager`, and `VfxOrchestrator` wire together for server-authoritative gameplay with clean client VFX playback.

## Intent

`VFXReaction` is the reaction layer between confirmed gameplay events and visual timelines.

Gameplay authority stays on server. Visual authority stays on clients.  
`VfxManager` and `VfxOrchestrator` should never become gameplay authority.

> **Agents:** `@vfx-broadcast` (who receives the remote) · `@vfx-orchestrator-wiring` (client play after receive).

---

## Core Roles

### `SkillManager` (Server)

- Validates cast requests (cooldown, mana, legal state)
- Reads `SkillData` (damage, stun, lifesteal, charge time, etc.)
- Starts/cancels/resolves skill execution
- Owns gameplay projectile/hitbox flow and damage decisions

### `StateManager` (Server)

- Tracks runtime state (`Idle`, `Charging`, `Released`, `Interrupted`, `Stunned`)
- Enforces state transitions and interruption rules
- Supplies checks for `SkillManager` (`canCast`, `isInterrupted`)

### `VfxManager` (Client)

- Receives replicated skill events from server
- Maps `skillId` and stage to `vfxSetId`
- Dispatches play/cancel requests to `VfxOrchestrator`

### `VfxOrchestrator` (Client)

- Plays the timeline for one VFX set
- Runs component actions in sequence/parallel with delays and conditions
- Handles stop/cancel/cleanup for active visual instances

---

## Canonical Event Flow

1. Client sends `CastSkillRequest(skillId, aimIntent)`.
2. Server `SkillManager` validates using `StateManager` and resources.
3. If valid, server enters `Charging` state and broadcasts stage start.
4. Client `VfxManager` receives stage event and plays charge VFX through orchestrator.
5. If interrupted, server cancels cast and broadcasts cancel event.
6. If charge completes, server releases skill and spawns gameplay projectile/hitbox.
7. Server resolves hit, damage, stun, lifesteal, and broadcasts impact.
8. Client plays impact/release visuals and cleans up prior stage effects.

---

## Orb Skill Example

`Orb` has two stage sets:

- `Charge` set for 2 seconds
- `Release` set when cast succeeds

### Interrupt behavior

- If interrupted during `Charging`, cast is canceled on server.
- Client receives cancel event and stops charge visuals.

### Spawn position ownership

- Orb gameplay spawn positions are server-authoritative.
- Client may send aim intent, but final positions come from server.
- If random offsets are used, server computes or provides deterministic seed.

---

## Data Contracts (Minimum)

### `SkillData` fields

- `skillId`
- `vfxSetId` or `vfxStages` map (`Charge`, `Release`, `Impact`, `Cancel`)
- `cooldown`
- `manaCost`
- `damage`
- `stunDuration`
- `lifestealPct`
- `chargeTime`

### Network events

- Client -> Server: `CastSkillRequest(skillId, aimIntent, clientCastId)`
- Server -> Client: `SkillRejected(clientCastId, reason)`
- Server -> Client: `SkillStageStarted(skillId, token, stage, context)`
- Server -> Client: `SkillCancelled(skillId, token, reason)`
- Server -> Client: `SkillImpact(skillId, token, projectileId, hitData)`

---

## Rules

- Server is authority for combat results.
- Clients are authority for local visual playback only.
- `VfxManager` is a dispatcher, not gameplay logic.
- `VfxOrchestrator` is a timeline runner, not skill validator.
- Interruption logic belongs to `StateManager` and `SkillManager`.

---

## Next Steps

1. Add shared event schema table for skill stage payloads.
2. Add cast token tracking to correlate stage/cancel/impact.
3. Add predictable stage naming (`Charge`, `Release`, `Impact`, `Cancel`).
4. Add debug tracing per cast token in `VfxManager`.

