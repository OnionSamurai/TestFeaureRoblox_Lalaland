# Feature devlog organization — packages, metadata, Obsidian

How **game features** documented under **`Devlog/Feature/`** relate to **Wally packages** and other devlog areas, and how to use **Obsidian Flavored Markdown** (see `.cursor/skills/devlog/obsidian-markdown`) to keep the vault navigable.

---

## Package usage vs feature

- **Packages** (Janitor, Charm, Networker, etc.) are **shared dependencies**; the inventory and API notes live under **`Devlog/Tooling/package-docs/`**, with the index in **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`**.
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
| `Tooling/package-docs/` | **Package** usage: `PACKAGES_OVERVIEW`, `janitor`, `charm`, `networker`, etc. |
| `Tooling/` | Git, MCP, prompts, workflow copies. |
| `Security/` | Module and security notes. |
| `Inventory/Tools/` | Tool-specific inventory notes. |

New **feature** notes go under the closest **`Feature/...`** subtree; link **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`** or a specific package doc when the design depends on it.

---

## Recommended frontmatter (Feature notes)

As of **2026-05-05**, every note under **`Devlog/Feature/`** (except duplicate READMEs managed separately) includes YAML at the top with **`packages`** / **`related`** where applicable. **New** notes should follow the same pattern. Names align with Obsidian **Properties** conventions (see `.cursor/skills/devlog/obsidian-markdown/references/PROPERTIES.md`).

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
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Feature/CoreLog/Card-Summon-Battle-Core]]"
---
```

**`packages`:** use **Wally package keys** (e.g. `janitor`, `networker`, `signalplus`)—same strings as in **`Devlog/Tooling/package-docs/PACKAGES_OVERVIEW.md`**.

**`feature_area`:** keeps Bases / Dataview-style filters consistent if you add them later.

**`related`:** prefer **`[[wikilinks]]`** to other vault notes (paths relative to vault root `Devlog/`).

---

## Wikilinks and package docs

- From a feature note, link the overview: **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`**.
- Link a **specific** library when the note depends on it: e.g. **`[[Tooling/package-docs/janitor]]`**, **`[[Tooling/package-docs/networker]]`** (file names must match note titles in Obsidian if resolution is by filename).

---

## Using Cursor Obsidian skills when organizing

When adding or restructuring **`Devlog/`**, prefer:

| Skill (`.cursor/skills/devlog/`) | Use |
|---------------------------|-----|
| `obsidian-markdown` | Frontmatter, tags, wikilinks, callouts on feature docs. |
| `obsidian-bases` | Optional **`.base`** files later if you want table/card views over properties. |
| `json-canvas` | **`.canvas`** maps for feature/system diagrams stored next to the notes they describe. |

Invoke by **`@.cursor/skills/devlog/obsidian-markdown/SKILL.md`** or ask to follow that skill while editing the vault.

### Wally / Luau (read package docs in Tooling)

When writing or reviewing **game code** that should use this repo’s **Wally** stack, use the Cursor skill **`package-docs`** — **`.cursor/skills/coding-practice/package-docs/SKILL.md`**. It points agents at **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`**, **`[[Tooling/package-docs/CONVENTIONS]]`**, and the right **`[[Tooling/package-docs/...]]`** file for each package.

---

## Cursor skills by scope

Invoke with `@skill-name` in chat. Skills are grouped under **`.cursor/skills/<category>/`** — see **`.cursor/skills/README.md`** for paths. Canonical detail stays in linked Devlog notes.

### 1) Architecture (`.cursor/skills/architecture/`)

*How we structure the repo, boot the game, move data safely, and keep domains from bleeding.*

| Skill | When |
|-------|------|
| `@repo-folder-map` | Where files go (`server` / `client` / `shared`, `bootstrap/`, `Remotes/`) |
| `@feature-module-packing` | Feature folder + workers + `Main.client` phased startup |
| `@shared-vs-server-security` | What may live in `src/shared` vs `src/server` |
| `@remote-networking` | Remotes, client intent, server validate & push |
| `@data-service-profile` | One profile, per-type modules, write gate, join races |
| `@session-profile-source-of-truth` | Battle session writer vs profile mirror (e.g. active summon) |
| `@scope-layer-design` | Cross-feature boundaries (authority, bridge, vocabulary) |

**Key docs:** **`[[Feature/Architecture/Server-Namespace-Hierarchy]]`**, **`[[Security/Module-Organization-Security]]`**, **`[[Guideline/Data-Roles-And-Scope-Glossary]]`**.

### 2) Features (`.cursor/skills/features/`)

*Domain-specific pipelines once project bones exist.*

| Skill | Domain | When |
|-------|--------|------|
| `@skill-effect-pipeline` | Battle / cards | New `effects`, `EffectRegistry`, heal/VFX on play |
| `@vfx-broadcast` | VFX | Who receives server-fired VFX remotes |
| `@vfx-orchestrator-wiring` | VFX | Tags, orchestration attrs, `VfxManager` after receive |
| `@asset-batch-assignment` | Assets / load | CORE / PROFILE / EVENT batch for a new asset |
| `@roblox-hud-1080p` | UI | 1080p design canvas scaling on all devices |
| `@game-balance-design-factory` | Balance | Card-energy / tempo math from balance canvas |
| `@maximum-simplicity` | UI | Opt-in HUD uniformity workflow |

**Example docs (no separate skill):** Monster AI → **`[[Feature/Architecture/Monster-Behavior-Component-Architecture]]`** (uses `@feature-module-packing`); targeting → **`[[Feature/CoreLog/Battle-Targeting-Reorg-Architecture]]`**.

### 3) Coding practice (`.cursor/skills/coding-practice/`)

*Repo conventions — packages, tests, logging, doc sync.*

| Skill | When |
|-------|------|
| `@package-docs` | Which Wally package + doc pattern to use |
| `@testez-spec` | TestEZ / Lune regression specs (opt-in) |
| `@sensitive-debug-triage` | `sensitive` + `debugWeight` log classification |
| `@updatedoc` | Sync Devlog / CoreLog after explicit doc refresh |

**Rules (always-on):** `janitor-cleanup`, `structural-rename-refactor`, `docs-packages-patterns`, `mocktest-temporary-workflow`.

---

## Related

- **`[[Guideline/Data-Roles-And-Scope-Glossary]]`** — data role terms + skill index (short)
- **`[[Obsidian-Devlog-Workflow]]`** — vault + Cursor workflow
- **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`** — Wally packages
