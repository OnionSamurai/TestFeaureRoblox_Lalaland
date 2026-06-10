---
title: "Feature devlog — map"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/moc
packages: []
related:
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Guideline/Obsidian-Devlog-Workflow]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
---

# Feature

Design and architecture notes for **game features** (battle, summon, VFX, networking, data). **Wally packages** are documented under **`Tooling/package-docs/`**; link them from individual feature notes via frontmatter **`packages`** and wikilinks.

> [!tip] Organization
> See **`[[Guideline/Feature-Package-Devlog-Organization]]`** for folder roles, recommended YAML metadata, and package ↔ feature relations.

Each note under **Architecture/**, **CoreLog/**, **VFX/**, and **Moocktestlist/** includes YAML **`packages`** (Wally keys when relevant), **`related`** (wikilinks to package docs and cross-notes), and optional callouts for quick scanning in Obsidian.

## Subfolders

| Folder | Contents |
|--------|----------|
| **Architecture/** | Server/client, state, remotes, namespaces, DataService, startup, catalogs |
| **CoreLog/** | Card, summon, battle loop, progression, hand, targeting — see **`[[CoreLog/README]]`** |
| **VFX/** | VFX managers, orchestration, reaction flows |
| **Moocktestlist/** | `Featurelist.md` (script index) · `Mocktest-Structure.md` (layers & folders) |

## Entry points

- **Sketch / early ideas (non-spec):** `[[Sketch/README]]`
- **Central debug logging (levels, TRACE, buffer, policy):** `[[Central-DebugLog-Architecture]]`
- **Debug / MCP workflow:** `[[Tooling/MCP-Debugging-Workflow]]`
- **Packages (Wally):** `[[Tooling/package-docs/PACKAGES_OVERVIEW]]`

