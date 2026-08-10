---
title: "VFX Project Structure"
date: 2026-06-19
feature_area: vfx
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/vfx
packages:
  - janitor
related:
  - "[[Kit/Feature/VFX/Vfx-Target-Resolution]]"
  - "[[Kit/Feature/StarterKit/README]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Feature/README]]"
---

# VFX Project Structure

## Layout

```text
src/
  client/
    vfx/
      VfxDispatchClient.luau          # PlayVfx listener
      VfxClientOrchestratorRegister.luau
      sets/
        tagged_vfx/                   # LocalScript registrations
        trail_spiral/
      triggers/
        TestVfxClickSpawn.client.luau # Studio click test
  shared/
    vfx/
      VfxTargetRef.luau
      VfxTargetResolver.luau
      TaggedAnchorLookup.luau
      VfxAnchorConfig.luau
      VfxOrchestratorPayload.luau
      VFXcontroller/
        VfxManager.luau
        TaggedVfxOrchestrator.luau
        TaggedTrailSpiralOrchestrator.luau
        TargetResolver.luau
      components/                     # Lower-level motion helpers
  server/
    bootstrap/Vfx/VfxNetwork.luau
    Remotes/init.luau                 # PlayVfx remote
```

## Flow

1. Server builds **`PlayVfxPayload`** and fires **`PlayVfx`**.
2. **`VfxDispatchClient`** receives payload, builds orchestrator table.
3. **`VfxManager.play(vfxSetId, payload)`** runs registered handler.
4. Orchestrator clones tagged **`VFXset`** assets from `ReplicatedStorage.Assets/VFXs/`.

See [[Kit/Feature/VFX/Vfx-Target-Resolution]] for target resolution layers.
