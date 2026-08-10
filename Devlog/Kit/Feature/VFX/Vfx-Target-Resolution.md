---
title: "VFX Target Resolution"
date: 2026-06-19
feature_area: vfx
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/vfx
packages: []
related:
  - "[[Kit/Feature/VFX/Ochestrator-map]]"
  - "[[Kit/Feature/VFX/Skill-VFX-Manager-Flow]]"
  - "[[Kit/Feature/StarterKit/README]]"
  - "[[Kit/Feature/README]]"
---

# VFX Target Resolution

Purpose: document how VFX finds **where to spawn** and **self / ally / enemy relationship** without UI session stores.

## Two resolver layers (do not merge)

| Layer | Module | Job |
|-------|--------|-----|
| **VFX destination (shared)** | `vendor/StarterKit/shared/vfx/VfxTargetResolver.luau` | `VfxTargetRef` → world `CFrame` |
| VFX follow (shared) | `vendor/StarterKit/shared/vfx/VFXcontroller/TargetResolver.luau` | Asset attrs `Target` / `TargetFollow` on cloned VFXset |

Gameplay targeting (who can be hit) lives in **your game's server systems**. VFX dispatch only needs **`VfxTargetRef`** / **`PlayVfxPayload`**.

## `VfxTargetRef` contract

```lua
export type Affiliation = "self" | "ally" | "enemy" | "world"
export type AnchorKind = "localPlayer" | "player" | "companion" | "entity" | "worldPoint" | "freeRay"
```

Configure world lookup tags in **`VfxAnchorConfig.luau`**.

## Client dispatch flow

```text
Server PlayVfx
  → Client VfxDispatchClient
  → VfxOrchestratorPayload.buildOrchestratorPayload
  → VfxTargetResolver.resolveFromPayload → spawnCFrame
  → VfxManager.play(bundleId) → TaggedVfxOrchestrator
  → VFXcontroller/TargetResolver (Target attrs on clone)
```

## Module map

| Path | Role |
|------|------|
| `vendor/StarterKit/shared/vfx/VfxTargetRef.luau` | Types + `fromPlayVfxPayload` |
| `vendor/StarterKit/shared/vfx/VfxTargetResolver.luau` | Ref → `CFrame` |
| `vendor/StarterKit/shared/vfx/TaggedAnchorLookup.luau` | Tagged entity by `EntityId` |
| `vendor/StarterKit/shared/vfx/VfxAnchorConfig.luau` | Tag/attr names for your game |
| `vendor/StarterKit/shared/vfx/VfxOrchestratorPayload.luau` | Wire table → orchestrator payload |
| `vendor/StarterKit/client/vfx/VfxDispatchClient.luau` | `PlayVfx` listener |
| `vendor/StarterKit/server/bootstrap/Vfx/VfxNetwork.luau` | Server fire helper |
