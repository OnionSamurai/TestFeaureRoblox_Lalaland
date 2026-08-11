---
title: "VFX System Devlog"
date: 2026-05-05
feature_area: vfx
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/vfx
packages: []
related:
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
# VFX System Devlog

> Source of truth: `Devlog/Feature/VFX/VFX_DEVLOG.md`

## Intent

Re-align team understanding of VFX and gameplay wiring.

This document reflects current repo status first, then target architecture.
It replaces older assumptions that every set already has an orchestrator.

---

## Current Reality (as of this update)

- `VfxManager` exists and is used as the central VFX entry point.
- Effects can be registered and played by id (`vfxId`).
- There is currently **no implemented `VfxOrchestrator` module/class** in the runtime architecture.
- Per-skill stage flow (`Charge`, `Release`, `Impact`, `Cancel`) is a design target, not fully standardized yet.

Implication: today we should treat `VfxManager` as dispatcher + registry, while timeline/orchestration behavior is still being formalized.

### Runtime Update: VFXcontroller Folder

- Canonical controller path is now `src/shared/vfx/VFXcontroller`.
- `VfxManager` has been added there as the main dispatcher module.
- `TaggedVfxOrchestrator` now lives there and is wired through `VfxManager`.
- Client trigger path (`T` key test) calls `VfxManager.play("TaggedVfxOrchestrator", { tagName = "VFXtest" })`.
- Compatibility shims remain at old paths (`src/shared/vfx/VfxManager.luau` and `src/shared/vfx/components/TaggedVfxOrchestrator.luau`) so existing references do not break during migration.

### Particle Behavior Note (Editor vs Runtime)

- Particle visuals can differ between Studio editor viewport and runtime play sessions.
- A common cause is runtime graphics quality / particle LOD throttling, which can reduce effective visible emission rate.
- When validating VFX, compare results at controlled graphics levels (manual quality) and test both Studio play + live client conditions.

### Cloud VFX bundles (Heal — resolved 2026-06-19)

- First composed cloud bundle: `Assets/VFXs/VFXset/Skills/Heal` via `VfxCloudBundleRegistry` + `VfxBundleLoadService`.
- Playback splits **particle clone** (`TaggedVfxOrchestrator` + `VfxHealParticlePrune`) and **trail clone** (`TaggedTrailSpiralOrchestrator` from RS `Asset_VFX_Dual_orbit_trail`).
- Mocktest: G → VFX → Cloud VFX harness (`VfxCloudHarness` policy key).
- Troubleshooting / why-it-works: **[[Feature/CoreLog/Heal-Cloud-VFX-Playbook]]**.

---

## Corrected Role Boundaries

### `SkillManager` (Server, gameplay authority)

- Validates skill requests from clients
- Enforces cooldown, mana cost, and cast legality
- Reads `SkillData` gameplay fields (damage, stun, lifesteal, charge time)
- Executes authoritative projectile/hitbox and damage outcomes

### `StateManager` (Server, runtime state authority)

- Tracks states (`Idle`, `Charging`, `Released`, `Interrupted`, `Stunned`)
- Enforces legal transitions
- Handles interruption/cancel checks used by `SkillManager`

### `VfxManager` (Client, visual dispatch authority)

- Receives replicated gameplay stage events
- Maps `skillId` + `stage` to visual set id
- Starts/stops local visual playback

### `VfxOrchestrator` (Planned, not yet implemented)

- Planned role: timeline runner for one VFX set
- Planned scope: sequencing, delays, conditions, cleanup, stage cancellation
- Until implemented, this responsibility is handled directly by current set logic and/or manager-level routines

---

## Canonical Flow (Server Gameplay + Client VFX)

1. Client sends `CastSkillRequest(skillId, aimIntent)`.
2. Server `SkillManager` validates with `StateManager`.
3. If invalid: server replies reject.
4. If valid: server starts charge state and emits stage event.
5. Clients receive stage event via `VfxManager` and play `Charge` visuals.
6. If interrupted: server cancels cast and emits cancel event.
7. If success: server releases skill, spawns gameplay projectile/hitbox, resolves hits.
8. Server emits impact/result events; clients play `Release/Impact` visuals.

Rule: gameplay outcomes are server-authoritative; visuals are client-side reactions.

---

## Orb Skill Clarification

For Orb-type skills with random nearby spawn points:

- Client may send only intent (`aim`, target direction, optional cursor point).
- Server computes final spawn positions and random offsets.
- Server replicates final spawn payload to clients.
- Clients render visuals from server-approved positions.

This keeps all players in sync and avoids client-authoritative spawn drift.

---

## Data Contract Baseline

### `SkillData` (authoritative config)

- `skillId`
- `cooldown`
- `manaCost`
- `damage`
- `stunDuration`
- `lifestealPct`
- `chargeTime`
- `vfxStages` (`Charge`, `Release`, `Impact`, `Cancel`) or equivalent mapping

### Network events (minimum)

- Client -> Server: `CastSkillRequest(skillId, aimIntent, clientCastId)`
- Server -> Client: `SkillRejected(clientCastId, reason)`
- Server -> Client: `SkillStageStarted(skillId, castToken, stage, context)`
- Server -> Client: `SkillCancelled(skillId, castToken, reason)`
- Server -> Client: `SkillImpact(skillId, castToken, hitData)`

---

## Updated Team Rules

- `VfxManager` is the bridge for external VFX calls.
- Do not place gameplay authority (damage/hit validation) in VFX systems.
- `SkillManager` + `StateManager` own gameplay truth.
- Any orchestration language in docs is **planned** until `VfxOrchestrator` is implemented.
- New work should document whether it targets **current runtime path** or **planned orchestrator path**.

---

## Next Steps

1. Create a lightweight stage event schema shared by server/client.
2. Add cast token correlation for start/cancel/impact lifecycle.
3. Decide and document where temporary timeline logic lives before orchestrator exists.
4. Implement `VfxOrchestrator` only after event schema and stage naming are stable.

