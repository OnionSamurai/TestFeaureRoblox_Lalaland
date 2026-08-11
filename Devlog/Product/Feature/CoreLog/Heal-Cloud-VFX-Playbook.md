---
title: "Heal Cloud VFX Playbook"
date: 2026-06-19
feature_area: vfx
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - devlog/vfx
  - game/vfx-client
related:
  - "[[Feature/VFX/Ochestrator-map]]"
  - "[[Feature/VFX/VFX_DEVLOG]]"
  - "[[Feature/Moocktestlist/Featurelist]]"
  - "[[Feature/CoreLog/Asset-Batch-Architecture]]"
---

# Heal Cloud VFX Playbook

> **Status:** resolved (2026-06-19). Documents **why** the Heal cloud bundle works in mocktest and what to check if it regresses.
>
> **Reuse / extract:** kit model + `extract VFX "Heal"` gate → [[Kit/Feature/VFX/Feature-FX-Reuse-Split]] · skill `@extract-vfx`.

## Intent

Heal is the first **composed cloud VFX bundle** (`VfxCloudBundleRegistry` → `VfxBundleLoadService` → `VfxBundleMount`). It combines **particle emitters** and **dual CW/CCW orbit trails** on the player. This note captures the split playback model and the bugs that made it look broken before the fix.

---

## Asset layout (ReplicatedStorage)

Path: `ReplicatedStorage.Assets.VFXs.VFXset.Skills.Heal`

| Piece | Role | Stays in RS? |
|-------|------|--------------|
| Heal folder root | `VFXset` tag; particle emitters under `Profile/Orbit/profile1/phase1/particle` | Yes — preload template |
| `profile1` cloud mount | Orbit profile geometry / phase parts | Yes |
| `Asset_VFX_Dual_orbit_trail` | TrailBeam template (`Model` → `TrailBeam` → Parts + `Trail`) | Yes — **cloned by trail orchestrator only** |
| `Trail_spiral` parts (×2 under `profile1.phase1`) | `TrailSpiralProfile` markers (CW / CCW attrs) | Yes — **markers only**, not workspace rig |

Cloud compose (`VfxCloudBundleRegistry`):

- `profile1` + `Asset_VFX_Dual_orbit_trail` mounted under `Profile/Orbit`
- `orchestrationDefaults`: `Target=self`, `TargetFollow=true`

---

## Playback model (two orchestrators, one play call)

`TaggedVfxOrchestrator.play` with `includeTrail=true` runs **two parallel paths**:

```mermaid
flowchart LR
  A[VfxManager.play Heal] --> B[TaggedVfxOrchestrator]
  A --> C[TaggedTrailSpiralOrchestrator]
  B --> D[Clone Heal Folder → Workspace]
  D --> E[VfxHealParticlePrune]
  E --> F[Emitters + follow HRP]
  C --> G[For each TrailSpiralProfile leaf]
  G --> H[Clone Asset_VFX_Dual_orbit_trail from RS]
  H --> I[Workspace profile1_cw / profile1_ccw]
  I --> J[TrailSpiral_heal + HideMoverMesh]
```

**Rule:** trail templates live in RS. The particle workspace clone must **not** copy trail rigs into `Workspace.Heal`.

---

## Symptoms we saw (before fix)

| Symptom | User-visible effect |
|---------|---------------------|
| FX frozen at first spawn point | Particles/trails did not follow character |
| Extra rig at feet | Anchored `Trail_spiral` / dual-orbit template visible under player |
| Single orbit only | One spiral instead of CW + CCW pair |
| No dive to center at end | Trails ended in orbit, never returned to HRP center |
| `GetDebugId` errors in client | Debug logging crashed in play (plugin-only API) |

---

## Root causes and fixes

| Root cause | Fix | Module |
|------------|-----|--------|
| **Entire Heal folder cloned to Workspace**, including `Asset_VFX_Dual_orbit_trail` and `Trail_spiral` profile parts | **`VfxHealParticlePrune`** strips dual-orbit mount + all `TrailSpiralProfile` descendants from the **particle clone only**; disables any leftover `Trail` on that clone | `VfxHealParticlePrune.luau`, called from `TaggedVfxOrchestrator` |
| Mocktest used snapshot spawn (`preferResolvedTarget=true`) while attrs requested follow | Harness sets **`preferResolvedTarget=false`** so `TargetFollow` + realtime HRP resolve win | `VfxCloudHarnessActions.luau` |
| **Heal root is a Folder** — `PivotTo` only runs for Model/BasePart, so emitters stayed at template world origin (~0,0,0) | **`applyWorldCFrame`** offsets Folder top-level parts; follow uses the same path; parent particle clones to **Workspace** (not HRP) | `TaggedVfxOrchestrator.luau`, helpers in `VfxSpawnDebug.luau` |
| Anchored parts blocked follow | Unanchor follow roots when `TargetFollow` is active | `VfxSpawnDebug.prepareCloneForHrpFollow` |
| Trail orchestrator deduped to one profile per mount | Restore **all leaf** `TrailSpiralProfile` instances; unique clone names `profile1_cw` / `profile1_ccw` | `TaggedTrailSpiralOrchestrator` |
| `ResetAfterPlay=false` on heal trail path | Orchestrator sets **`ResetAfterPlay=true`** + **`HideMoverMesh=true`** so `TrailSpiral_heal` dives to center without showing mover mesh | `TaggedTrailSpiralOrchestrator`, `TrailRigVisibility` |
| Hand-tagging **`orbit`** alone | Does **not** spawn trails — need leaf **`TrailSpiralProfile`** markers; `orbit` is stamped at play by `TrailOrbitEnsure` | `TaggedTrailSpiralOrchestrator`, `TrailOrbitEnsure` |
| Trail resolver picked **`profile1`** (particles) as template via loose `TrailBeam` sibling scan → `trailCount: 0`, invisible after `HideMoverMesh` | Prefer named **`Asset_VFX_Dual_orbit_trail`**, skip profile-marker mounts, require `Trail` instances, accept Folder templates | `TaggedTrailSpiralOrchestrator` |
| Cloud mount merged duplicate RS subtrees | Composed cloud mounts skip RS merge — template stays single source under `Assets/VFXs/...` | `VfxBundleMount.luau` |

---

## Healthy mocktest log signature

G → VFX → Cloud VFX harness → play Heal. Expect:

1. **`particlePrunedTrailContent`** — `removedCount: 3` (dual-orbit mount + two `Trail_spiral` markers).
2. **`particleSpawnTree`** — `issueCount: 0`, `trailCount: 0`, `emitterCount: 7`, `partCount: 1`, `shouldFollow: true`.
3. **`trailProfilesResolved`** — `profileCount: 2` (cw + ccw).
4. Two **`trailSpawnTree`** entries — `profile1_cw` and `profile1_ccw`, `resetAfterPlay: true`, `hideMoverMesh: true`.
5. **`trailCleanupScheduled`** for both clones after ~2.35s.

Moving the character between plays should change `spawnCFrame` / `worldPos` in follow logs; FX should track HRP.

---

## Mocktest vs battle

| Context | `preferResolvedTarget` | Follow behavior |
|---------|------------------------|-----------------|
| **VfxCloudHarness** (G menu) | `false` | Realtime follow while effect plays |
| **Skill cast — self** (`SkillOrchestratorVfxUtil`) | `false` | Same as harness — `TargetFollow` tracks LocalPlayer HRP |
| **Skill cast — ally / enemy / free** | `true` | Snapshot at resolved cast position (witness-safe; follow is LocalPlayer-only today) |

**Why they differed before:** battle set `preferResolvedTarget = true` whenever `resolvedTargetKind` was set, so Heal froze at cast pose while harness kept following.

**Ally follow later:** needs `TargetResolver` (or payload follow root) to track `resolvedAllyUserId`, not only LocalPlayer — until then ally heals stay snapshot.

---

## Debug tooling

- Filter client output: `[VfxSpawn]` (`VfxSpawnDebug.luau`) — spawn trees list every part, emitter, trail, attachment.
- Do not use `GetDebugId` in client runtime; logs use `fullName` only.

---

## Related code

| Area | Path |
|------|------|
| Cloud registry | `src/shared/config/VfxCloudBundleRegistry.luau` |
| Bundle mount | `src/shared/vfx/VfxBundleMount.luau` |
| Particle play + prune | `src/shared/vfx/VFXcontroller/TaggedVfxOrchestrator.luau` |
| Trail play | `src/shared/vfx/VFXcontroller/TaggedTrailSpiralOrchestrator.luau` |
| Heal trail motion | `src/shared/vfx/components/TrailSpiral_heal.luau` |
| Target / follow | `src/shared/vfx/VFXcontroller/TargetResolver.luau` |
| Mocktest harness | `src/client_mocktest/vfx/VfxCloudHarnessActions.luau` |

Orchestrator attribute map: **[[Feature/VFX/Ochestrator-map]]** § Heal cloud dual-play.
