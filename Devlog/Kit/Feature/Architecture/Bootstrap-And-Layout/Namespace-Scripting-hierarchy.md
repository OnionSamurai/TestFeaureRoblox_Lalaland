---
title: "Namespace & Scripting Hierarchy"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
packages: []
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
---
## Packages in use

> [!note]- This note
> **Why:** Naming guide — pick packages per feature from the map.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

# Namespace & Scripting Hierarchy

When a feature (e.g. **Ice Slide**) groups all its components inside one folder, that structure has standard names in programming:

- **Feature folder / feature-based structure** — Code is organized by feature instead of by technical layer. The top-level folder is the feature; the files inside are that feature’s components (e.g. GroundDetection, IceMovement, MovementMode, SurfaceTag, init).

- **Module or package** — The folder is a single unit (module/package) with one entry point (e.g. `init.luau`). In Roblox/Luau, “module” is the usual term for a folder you `require` that returns an API.

- **Namespace** — The folder name acts as a namespace (e.g. `IceSlide.GroundDetection`, `IceSlide.MovementMode`), so names don’t collide and ownership is clear.

- **Encapsulation / high cohesion** — **Encapsulation**: the feature’s logic and data live inside that unit. **High cohesion**: everything in the folder serves one purpose (the feature).

In practice, this kind of hierarchy is often called a **feature folder** or **feature module**: one feature at the top level, with its components as sibling scripts inside it.

> **Agents:** `@feature-module-packing` Layer 1 — namespace + workers (**[[Kit/Feature/Architecture/Bootstrap-And-Layout/Module-workers-orchestration]]**). Layer 2 app startup: **[[Kit/Feature/Architecture/Bootstrap-And-Layout/Startup-Single-Entry-Point]]**.
