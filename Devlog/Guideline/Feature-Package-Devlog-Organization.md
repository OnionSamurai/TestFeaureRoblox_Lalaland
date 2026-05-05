# Feature devlog organization — packages, metadata, Obsidian

How **game features** documented under **`Devlog/Feature/`** relate to **Wally packages** and other devlog areas, and how to use **Obsidian Flavored Markdown** (see `.cursor/skills/obsidian-markdown`) to keep the vault navigable.

---

## Package usage vs feature

- **Packages** (Janitor, Charm, Networker, etc.) are **shared dependencies**; the inventory and API notes live under **`Devlog/Tooling/docs/`**, with the index in **`[[Tooling/docs/PACKAGES_OVERVIEW]]`**.
- A **feature** is a product concern (battle loop, VFX, networking, data) described in **`Devlog/Feature/`** and may **use** several packages.
- **Relation:** a feature note should list **`packages`** in frontmatter when the doc is about implementation that depends on those libraries—so you can see *which Wally deps matter* for that design without rereading the whole package index.

```mermaid
flowchart LR
  subgraph tool [Tooling / Wally]
    PO[PACKAGES_OVERVIEW]
    PD[per-package docs]
  end
  subgraph feat [Feature devlog]
    AC[Architecture]
    CL[CoreLog]
    VF[VFX]
  end
  PO --> PD
  feat -->|uses / requires| tool
  AC --> CL
```

---

## Devlog folder map (vault root = `Devlog/`)

| Path | Role |
|------|------|
| `Guideline/` | How to write the devlog, Obsidian workflow, **this** file. |
| `Feature/Architecture/` | Cross-cutting server/client, data, namespaces, remotes. |
| `Feature/CoreLog/` | Card / summon / battle / progression design. |
| `Feature/VFX/` | VFX orchestration, skills, structure. |
| `Feature/Moocktestlist/` | Mock / test feature lists. |
| `Tooling/docs/` | **Package** usage: `PACKAGES_OVERVIEW`, `janitor`, `charm`, `networker`, etc. |
| `Tooling/` | Git, MCP, prompts, workflow copies. |
| `Security/` | Module and security notes. |
| `Inventory/Tools/` | Tool-specific inventory notes. |

New **feature** notes go under the closest **`Feature/...`** subtree; link **`[[Tooling/docs/PACKAGES_OVERVIEW]]`** or a specific package doc when the design depends on it.

---

## Recommended frontmatter (Feature notes)

As of **2026-05-05**, every note under **`Devlog/Feature/`** (except duplicate READMEs managed separately) includes YAML at the top with **`packages`** / **`related`** where applicable. **New** notes should follow the same pattern. Names align with Obsidian **Properties** conventions (see `.cursor/skills/obsidian-markdown/references/PROPERTIES.md`).

```yaml
---
title: "<short title>"
date: YYYY-MM-DD
feature_area: architecture   # architecture | core-log | vfx | mocktest
doc_type: design             # design | roadmap | investigation | archive
status: active               # draft | active | superseded
tags:
  - devlog/feature
  - feature/<area>
packages:                    # Wally short names from wally.toml / PACKAGES_OVERVIEW
  - janitor
  - charm
related:
  - "[[Tooling/docs/PACKAGES_OVERVIEW]]"
  - "[[Feature/CoreLog/Card-Summon-Battle-Core]]"
---
```

**`packages`:** use **Wally package keys** (e.g. `janitor`, `networker`, `signalplus`)—same strings as in **`Devlog/Tooling/docs/PACKAGES_OVERVIEW.md`**.

**`feature_area`:** keeps Bases / Dataview-style filters consistent if you add them later.

**`related`:** prefer **`[[wikilinks]]`** to other vault notes (paths relative to vault root `Devlog/`).

---

## Wikilinks and package docs

- From a feature note, link the overview: **`[[Tooling/docs/PACKAGES_OVERVIEW]]`**.
- Link a **specific** library when the note depends on it: e.g. **`[[Tooling/docs/janitor]]`**, **`[[Tooling/docs/networker]]`** (file names must match note titles in Obsidian if resolution is by filename).

---

## Using Cursor Obsidian skills when organizing

When adding or restructuring **`Devlog/`**, prefer:

| Skill (`.cursor/skills/`) | Use |
|---------------------------|-----|
| `obsidian-markdown` | Frontmatter, tags, wikilinks, callouts on feature docs. |
| `obsidian-bases` | Optional **`.base`** files later if you want table/card views over properties. |
| `json-canvas` | **`.canvas`** maps for feature/system diagrams stored next to the notes they describe. |

Invoke by **`@.cursor/skills/obsidian-markdown/SKILL.md`** or ask to follow that skill while editing the vault.

### Wally / Luau (read package docs in Tooling)

When writing or reviewing **game code** that should use this repo’s **Wally** stack, use the Cursor skill **`wally-packages-docs`** — **`.cursor/skills/wally-packages-docs/SKILL.md`**. It points agents at **`[[Tooling/docs/PACKAGES_OVERVIEW]]`**, **`[[Tooling/docs/CONVENTIONS]]`**, and the right **`[[Tooling/docs/...]]`** file for each package.

---

## Related

- **`[[Obsidian-Devlog-Workflow]]`** — vault + Cursor workflow and skill install.
- **`[[Tooling/docs/PACKAGES_OVERVIEW]]`** — canonical package list and priority stack.
