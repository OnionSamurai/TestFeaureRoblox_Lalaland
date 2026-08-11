---
title: "Ochestrator map"
date: 2026-05-05
feature_area: vfx
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/vfx
  - game/vfx-client
packages:
  - janitor
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Guideline/Data-Roles-And-Scope-Glossary]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Feature/VFX/Feature-FX-Reuse-Split]]"
---

> **Agent workflow:** `@vfx-orchestrator-wiring` — read this map before changing tags or orchestration attributes.
> **Reuse / extract:** [[Kit/Feature/VFX/Feature-FX-Reuse-Split]] · `@extract-vfx` (only when user says `extract VFX "X"`).
> **Modifiable knobs:** `@vfx-modifiable-params` — user marks or agent asks; leave starter-kit orbit attrs alone unless asked.

## Packages in use

> [!abstract]- janitor
> **Why:** Orchestrator client paths.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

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
  - Resolved from ancestry by `VFXcontroller/TargetResolver` (VFX **follow** helper); copied/inherited to spawned clone when missing.
  - Accepted modes: `hrp`, `humanoidrootpart`, `character`, `self`, `player` (also boolean compatibility).
- `TargetFollow`
  - Optional boolean override from ancestry.
  - Relation:
    - `true` or unset: realtime follow behavior.
    - `false`: use snapshot spawn (`spawnCFrame`) path when provided.

**Not battle affiliation.** Spawn position and self/ally/enemy for dispatch come from **`VfxTargetRef`** → `src/shared/vfx/VfxTargetResolver.luau`. See **`[[Kit/Feature/VFX/Vfx-Target-Resolution]]`**.

### F) VFX destination contract (code, not Instance attrs)

- `VfxTargetRef` — shared type: `affiliation` + `anchorKind` + `anchorId` (+ optional snapshot fields).
- `VfxTargetResolver` — maps ref → `spawnCFrame` before orchestrator clone.
- `EncounterAnchorLookup` — enemy host lookup by `BattleTargetId` / `monster` tag.
- Client listener: `src/client/vfx/VfxDispatchClient.luau` (not CardHand).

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

## 5) Excluded from this map

Excluded intentionally: attributes used primarily for motion/visual parameter tuning (radius, height, speed, return timing, color sequences, and similar transform/runtime styling knobs), since this document is only for orchestrator identity/link wiring.
