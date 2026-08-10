---
title: "Skill VFX Manager Flow"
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
> **Why:** Client skill/VFX lifecycle.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

# Skill VFX Manager Flow

> Purpose: document payload meaning, ownership, and the canonical flow from skill input to VFX playback.

## Intent

Keep gameplay authority on server while keeping VFX responsive and predictable on clients.

This doc is a practical contract for how `SkillManager`, `StateManager`, and `VfxManager` communicate.

---

## What Payload Means

`payload` = the data bundle attached to an event or function call.

In this architecture:

- Server packs authoritative payload for gameplay stage events.
- Client scripts know the payload schema and parse it.
- Players do not need to see payload internals.

Example payload:

```lua
{
	skillId = "OrbSkill",
	stage = "Charge",
	castToken = "cast_00123",
	casterUserId = 42,
	spawnCFrame = CFrame.new(0, 5, 0),
	context = {
		clientCastId = "local_req_09",
		serverTime = 1234.56,
	},
}
```

---

## Authority Rules

- Server is authoritative for gameplay outcomes (hit, damage, stun, lifesteal).
- Client is authoritative only for local visual playback behavior.
- Client intent is a request, not truth.
- Do not trust client-generated hit/damage payload for gameplay.

---

## Canonical Skill -> VFX Flow

1. Client sends cast request:
   - `CastSkillRequest(skillId, aimIntent, clientCastId)`
2. Server `SkillManager` validates using `StateManager` and resource checks.
3. If invalid, server sends:
   - `SkillRejected(clientCastId, reason)`
4. If valid, server starts stage and broadcasts:
   - `SkillStageStarted(skillId, castToken, stage, payloadContext)`
5. Client receives stage event and calls:
   - `VfxManager.play(vfxSetId, payload)`
6. On interruption, server sends:
   - `SkillCancelled(skillId, castToken, reason)`
   and client cancels active VFX for `castToken`.
7. On hit/result, server sends:
   - `SkillImpact(skillId, castToken, hitData)`
   and client plays impact VFX.

---

## Orb Skill Notes

For Orb-type skills with random nearby release positions:

- Client can send aim intent only.
- Server computes final orb spawn positions/random offsets.
- Server replicates final spawn data to all clients.
- Clients render from server-approved data for synchronization.

---

## Suggested Shared Event Schema

Use shared type/contracts so both sides agree on payload shape.

Required fields for stage events:

- `skillId`
- `castToken`
- `stage` (`Charge`, `Release`, `Impact`, `Cancel`)
- `casterUserId`
- `serverTime`

Optional fields by stage:

- `spawnCFrame` / spawn list
- `targetId`
- `hitData`
- `reason` (for cancel/reject)

---

## Security and Robustness

- Validate all client requests server-side.
- Client should validate payload shape before use.
- Ignore unknown fields gracefully for forward compatibility.
- Use `castToken` to correlate start/cancel/impact lifecycle.

---

## Target resolution (dispatch layer)

Before orchestrator clone/play, the client maps server target metadata to a world anchor:

1. **`VfxTargetRef`** — `affiliation` (self/ally/enemy/world) + `anchorKind` + `anchorId`.
2. **`VfxTargetResolver`** — ref → `spawnCFrame` (player HRP, summon orb, encounter host, free ray).
3. **`VfxOrchestratorPayload`** — legacy `BattlePlayVfx` wire → orchestrator payload.
4. **`VfxDispatchClient`** — remote listener in `src/client/vfx/` (no HandApp).

Full contract: **`[[Kit/Feature/VFX/Vfx-Target-Resolution]]`**.

Asset-level follow after spawn still uses `VFXcontroller/TargetResolver` (`Target`, `TargetFollow` attrs).

---

## Quick Summary

- Payload is not "mystery data"; it is a shared schema contract.
- Authoritative payload for combat-driven VFX comes from server.
- `VfxTargetResolver` resolves spawn position; `VfxManager` plays stage-specific VFX reliably.

