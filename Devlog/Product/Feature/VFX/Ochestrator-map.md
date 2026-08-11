---
title: "Ochestrator map"
date: 2026-05-05
feature_area: vfx
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/vfx
  - game/vfx-client
packages:
  - janitor
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Guideline/Data-Roles-And-Scope-Glossary]]"
  - "[[Feature/README]]"
---

> **Agent workflow:** `@vfx-orchestrator-wiring` (`.cursor/skills/features/vfx-orchestrator-wiring/SKILL.md`) — read this map before changing tags or orchestration attributes.

## Packages in use

> [!abstract]- janitor
> **Why:** Orchestrator client paths.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Ochestrator map

Purpose: map only the orchestrator wiring for tags + identifying attributes (skill/profile/layer linking), and exclude transform/workspace-manipulation properties.

## 1) Orchestrator IDs (entry keys)

- `TaggedVfxOrchestrator`
  - Registered in client set bootstrap and called via `VfxManager.play("TaggedVfxOrchestrator", payload)`.
  - Payload commonly includes `tagName`, `sourcePath`, and optional `spawnCFrame`.
- `TaggedTrailSpiralOrchestrator`
  - Registered in client set bootstrap and called via `VfxManager.play("TaggedTrailSpiralOrchestrator", payload)`.
  - Uses tagged profile descendants, then forwards spawned model to `TrailDirector.play`.
- `TrailSpiral`
  - Triggered by click mock trigger and routed through `TrailDirector`.
  - Supports profile selection (`profileId`, `profileTag`) for choosing a live profile model.

## 2) Tag map (relation graph)

- `VFXset`
  - Root selection tag for both `TaggedVfxOrchestrator` and `TaggedTrailSpiralOrchestrator` (default when payload `tagName` is missing).
  - Relation: `Trigger -> VfxManager -> Tagged*Orchestrator -> CollectionService:GetTagged("VFXset")`.
- `TrailSpiralProfile`
  - Profile-layer selector inside a chosen `VFXset` root.
  - Relation: `TaggedTrailSpiralOrchestrator` scans descendants and only processes instances tagged `TrailSpiralProfile`.
- `TrailBeam`
  - Template/mover resolution tag used as profile fallback and as mover/follower selection in trail components.
  - Relation:
    - Fallback template source under profile when `TrailTemplateName` is absent.
    - Runtime mover/follower object tag in `TrailSpiral` / `TrailSpiral_heal`.
- `testVFX` (test trigger tag)
  - Click target tag for `TestVfxClickSpawn.client.luau`.
  - Relation: clicked tagged ancestor provides profile selectors (`TrailProfileId`, `TrailProfileTag`) forwarded to `VfxManager.play("TrailSpiral", payload)`.
- `orbit` (temporary preview tag)
  - Temporary mover tag path in `TrailSpiral` / `TrailSpiral_heal`.
  - Relation: optional alt animation path for tagged parts/attachments.
  - **Auto-ensure:** `TrailOrbitEnsure.ensureOnClone` stamps `orbit` on mover `BasePart`s at play (prefer parts under `TrailBeam`, else Trail Attachment owners). Uploaded cloud assets do not need a hand-applied `orbit` tag.

## 3) Identity/link attributes used by orchestrators

### A) Skill/dispatch-adjacent identifiers

- `vfxId` (string key in code path; not an Instance attribute)
  - Values used here: `TaggedVfxOrchestrator`, `TaggedTrailSpiralOrchestrator`, `TrailSpiral`.
  - Relation: trigger chooses `vfxId` -> `VfxManager` resolves handler.

### B) Profile identity and profile routing

- `TrailProfileId` (on clicked/tagged target in test trigger)
  - Read by `TestVfxClickSpawn` and forwarded as payload `profileId`.
- `TrailProfileTag` (on clicked/tagged target in test trigger)
  - Read by `TestVfxClickSpawn` and forwarded as payload `profileTag`.
- `ProfileId` (on live profile model in workspace)
  - Used by `TrailDirector.resolveLiveProfileModel`.
  - Relation: `payload.profileId` must match model attribute `ProfileId`.
- `profileTag` payload (from `TrailProfileTag`, defaults to `TrailSpiralProfile`)
  - Used to choose candidate tagged profile models before optional `ProfileId` filtering.
- `TrailTemplateName` (on profile object)
  - Used by `TaggedTrailSpiralOrchestrator` to resolve which template instance/model to clone from `ReplicatedStorage`.

### C) Layered orchestration timing/clone wiring (2nd/3rd layer linking)

- `EmitCount`
  - Root-level meaning (`TaggedVfxOrchestrator`): how many system clones to spawn from one tagged source.
  - Profile-level meaning (`TaggedTrailSpiralOrchestrator`): number of playback cycles for each profile.
  - Emitter-level meaning (`TaggedVfxOrchestrator`): burst count for emitter emit call.
- `EmitDelay`
  - Supports ancestry accumulation in `TaggedVfxOrchestrator` (`getAccumulatedEmitDelay`), so parent and child layers stack.
  - In `TaggedTrailSpiralOrchestrator`, profile-level scheduling delay per cycle.
- `EmitDuration`
  - Controls active duration window for scheduled emission/cleanup.
  - In trail orchestrator, combines with `EmitDelay` into cycle spacing.

### D) Target wiring attributes propagated by orchestrator

- `Target`
  - Resolved from ancestry by `TargetResolver`; copied/inherited to spawned clone when missing.
  - Accepted modes: `hrp`, `humanoidrootpart`, `character`, `self`, `player` (also boolean compatibility).
- `TargetFollow`
  - Optional boolean override from ancestry.
  - Relation:
    - `true` or unset: realtime follow behavior.
    - `false`: use snapshot spawn (`spawnCFrame`) path when provided.

### E) Behavior switch attribute at trail director layer

- `TrailBehavior`
  - `TrailDirector` routes model play to either `TrailSpiral` or `TrailSpiral_heal`.
  - This is orchestration routing metadata, not transform-manipulation.

## 4) Compact wiring chains

- T-key test chain:
  - `PlayTaggedVfxOnT` -> `VfxManager.play("TaggedVfxOrchestrator", { tagName="VFXset", sourcePath=... })`
  - `PlayTaggedVfxOnT` -> `VfxManager.play("TaggedTrailSpiralOrchestrator", { tagName="VFXset", sourcePath=... })`
- Tagged trail profile chain:
  - `VFXset` root -> descendant `TrailSpiralProfile` -> resolve `TrailTemplateName`/`TrailBeam` template -> clone -> `TrailDirector` -> `TrailBehavior`.
- Click profile chain (test):
  - clicked `testVFX` ancestor -> read `TrailProfileId`/`TrailProfileTag` -> payload `profileId`/`profileTag` -> match workspace tagged profiles (`profileTag`) -> optional `ProfileId` exact match.

## 5) Heal cloud dual-play (particle + trail split)

Reference playbook: **[[Feature/CoreLog/Heal-Cloud-VFX-Playbook]]**.

- **One `TaggedVfxOrchestrator.play`** with `includeTrail=true` fans out to:
  - **Particle path** — resolve source via `VfxSourceResolver` (cloud mount under RS or RS fallback) → clone `VFXset` Folder (`Skills/Heal`) → `VfxHealParticlePrune` removes `Profile/Orbit/Asset_VFX_Dual_orbit_trail` and all `TrailSpiralProfile` descendants from the **workspace particle clone** only.
  - **Trail path** — `TaggedTrailSpiralOrchestrator` uses the same `VfxSourceResolver` root, reads leaf `TrailSpiralProfile` markers (CW/CCW), clones sibling `Asset_VFX_Dual_orbit_trail` per profile → `Workspace.profile1_cw` / `profile1_ccw` → `TrailBehavior=Heal`.
- **Do not** parent `Asset_VFX_Dual_orbit_trail` into the particle workspace clone; Orbit template is the trail clone source.
- Cloud compose defaults (`VfxCloudBundleRegistry`): `Target=self`, `TargetFollow=true` applied at mount via `VfxBundleMount.applyOrchestrationDefaults`.
- After a template **Pull**, kit baseline orchestrators must keep these requires — Pull replaces `vendor/StarterKit/shared/vfx/**` and can drop local wiring if not re-applied / PushBack.

### F) Heal trail runtime attrs (set on trail clone by orchestrator)

- `ResetAfterPlay` — `true` on heal trail clones so `TrailSpiral_heal` runs return-to-center tween after orbit.
- `HideMoverMesh` — `true` so mover parts stay invisible while `Trail` remains visible.

### G) Payload flags (not Instance attributes)

- `preferResolvedTarget` — when `true`, uses snapshot `spawnCFrame` even if `TargetFollow` is set. Mocktest harness uses `false`; skill cast path may use `true` (see playbook § Mocktest vs battle).

## 6) Excluded from this map

Excluded intentionally: attributes used primarily for motion/visual parameter tuning (radius, height, speed, return timing, color sequences, and similar transform/runtime styling knobs), since this document is only for orchestrator identity/link wiring.
