---
title: "VFX Project Structure"
date: 2026-05-05
feature_area: vfx
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/vfx
  - game/vfx-client
packages: []
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!note]- This note
> **Why:** Folder layout — client glue often **`janitor`**.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# VFX Project Structure

> Source of truth: `Devlog/Feature/VFX/VFX_STRUCTURE.md`

## Target Layout

```text
src/
  client/
    vfx/
      sets/
        trail_spiral/
          TrailSpiralPreview.client.luau
      triggers/
        TestVfxClickSpawn.client.luau
    init.client.luau
    water.client.luau

  shared/
    vfx/
      VfxManager.luau
      components/
        TrailSpiral.luau             (canonical reusable component module)
    VfxManager.luau            (compat shim -> shared/vfx/VfxManager)
```

## Conventions

- `client/vfx/sets/<set_name>/...`:
  - VFXset orchestrator scripts and set-specific runners.
- `client/vfx/triggers/...`:
  - Input/click/test hooks that call `VfxManager`.
- `shared/vfx/...`:
  - Cross-set manager/contracts and shared VFX utilities.
- Root old paths can remain as shims temporarily during migration.

## Current Migration Notes

- `TrailSpiralPreview` moved to:
  - `src/client/vfx/sets/trail_spiral/TrailSpiralPreview.client.luau`
- `TrailSpiral` reusable module canonical file moved to:
  - `src/shared/vfx/components/TrailSpiral.luau`
- `TestVfxClickSpawn` moved to:
  - `src/client/vfx/triggers/TestVfxClickSpawn.client.luau`
- `VfxManager` canonical file moved to:
  - `src/shared/vfx/VfxManager.luau`
- Old root scripts were converted to compatibility stubs/shim.

