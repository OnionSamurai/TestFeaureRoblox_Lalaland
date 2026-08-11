---
title: "Module as worker, client/server as orchestrator"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/architecture
  - game/world-movement
packages: []
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!note]- This note
> **Why:** Orchestrator pattern; see **`game/world-movement`** on **`[[Feature/Game-Features-Package-Map]]`** (**`janitor`** in Ice Slide, etc.).

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Module as worker, client/server as orchestrator

- **Modules** are like **workers**: they contain the logic (ground detection, surface tag check, movement mode, ice movement). Each module does one job.
- **Client** (or **server**) scripts **orchestrate** these workers: they decide when and in what order to call the modules. They don’t implement the rules; they coordinate the workflow.
- So: build modules first (workers), then use client/server scripts to orchestrate them.

> **Agents:** `@feature-module-packing` Layer 1 — workers + feature bootstrap; Layer 2 **[[Feature/Architecture/Startup-Single-Entry-Point]]** for `Main.client`.
