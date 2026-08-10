---
title: "Starter Kit — folder map"
date: 2026-08-01
feature_area: starter-kit
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
related:
  - "[[Kit/Feature/StarterKit/README]]"
  - "[[Kit/Feature/StarterKit/StarterKit-Manifest]]"
  - "[[Kit/Feature/StarterKit/Maketemplate]]"
---

# Folder map (navigation)

Canonical layout for RBXTemplate and every game that vendors it. Agents: also see always-on rule `.cursor/rules/kit/project-folder-map.mdc`.

## Big picture

```mermaid
flowchart TB
  subgraph sync [Syncs with RBXTemplate]
    vendor["vendor/StarterKit\nCODE KIT"]
    kitDocs["Devlog/Kit\nDOC KIT"]
  end
  subgraph game [This game only]
    src["src/\nGAME CODE"]
    product["Devlog/Product\nGAME DOCS"]
  end
  template[(RBXTemplate)]
  template -->|"Pull"| vendor
  template -->|"Pull -IncludeMeta"| kitDocs
  vendor -->|"PushBack"| template
  kitDocs -->|"PushBack -IncludeMeta"| template
```

## Disk → meaning

| Disk path | Meaning | Pull? | PushBack? |
|-----------|---------|-------|-----------|
| `vendor/StarterKit/shared/` | Shared kit modules (vfx, Status, Debug, config, Mocktest, world) | Yes | Yes |
| `vendor/StarterKit/client/` | Client kit (vfx, ui/AdminShell, LiveAdmin, bootstrap, world) | Yes | Yes |
| `vendor/StarterKit/server/` | Server kit (Remotes, bootstrap, LiveAdminConfig) | Yes | Yes |
| `vendor/StarterKit/client_mocktest/` | Dev Admin Menu (G) — default Rojo only | Yes | Yes |
| `vendor/StarterKit/server_mocktest/` | Mocktest registry / harnesses — default Rojo only | Yes | Yes |
| `src/server/Main.server.luau` | Game server entry | No | No |
| `src/client/Main.client.luau` | Game client entry | No | No |
| `src/server/config/ProfileConfig.luau` | **Per-game** DataStore names | No | No |
| `src/**` (new features) | Battle, cards, economy, … | No | No |
| `Devlog/Kit/**` | Universal guides | With `-IncludeMeta` | With `-IncludeMeta` |
| `Devlog/Product/**` | Diary, TaskNotes, this-game Feature logs | No | No |
| `Packages/` | Wally packages | No (use wally) | No |
| `.cursor/rules/kit/` | Universal Cursor rules | With `-IncludeMeta` | With `-IncludeMeta` |
| `.cursor/rules/product/` | This-game Cursor rules | No | No |
| `.cursor/skills/kit/` | Universal skills + `_route` | With `-IncludeMeta` | With `-IncludeMeta` |
| `.cursor/skills/product/` | This-game skills | No | No |
| `scripts/template-kit.ps1` | Sync script (self-updates from remote, then re-runs) | Meta | Meta |
| `scripts/kit-bootstrap.ps1` | Stable entry: refresh script then delegate (no MetaPaths) | Meta | Meta |

## Disk → Studio (Rojo)

| Disk | Studio |
|------|--------|
| `vendor/StarterKit/shared/vfx` | `ReplicatedStorage.Shared.vfx` |
| `vendor/StarterKit/shared/Status` | `ReplicatedStorage.Shared.Status` |
| `vendor/StarterKit/client/vfx` | `StarterPlayerScripts.Client.vfx` |
| `vendor/StarterKit/server/bootstrap` | `ServerScriptService.Server.bootstrap` |
| `src/server/Main.server.luau` | `ServerScriptService.Server.Main` |
| `src/client/Main.client.luau` | `StarterPlayerScripts.Client.Main` |
| `vendor/StarterKit/server_mocktest` | `ServerScriptService.Mocktest` (default only) |
| `vendor/StarterKit/client_mocktest` | `StarterPlayerScripts.Mocktest` (default only) |

There is **no** `vendor` Instance in the DataModel — only the mapped children.

## Where to put new work

| You are building… | Put it in… |
|-------------------|------------|
| Reusable VFX / status / admin / mocktest harness for all games | `vendor/StarterKit/…` (+ Rojo map if new top-level folder) |
| Universal how-to / architecture note | `Devlog/Kit/…` |
| Universal Cursor rule | `.cursor/rules/kit/…` |
| Universal skill | `.cursor/skills/kit/…` (+ `_route` row) |
| This game’s combat, cards, UI screens, economy | `src/…` (+ Rojo map for new Shared/Client/Server children) |
| This game’s design diary / feature log / tasks | `Devlog/Product/…` |
| This game’s Cursor-only policy | `.cursor/rules/product/…` |
| This game’s skill | `.cursor/skills/product/…` |

## Maketemplate (on-demand)

When building a **new reusable feature into the kit**, follow [[Kit/Feature/StarterKit/Maketemplate]] (frame → place → implement → Rojo → docs → verify → optional PushBack). Do not load that full checklist every turn — only on **Maketemplate** / **into template**.

## Commands

### Push project vs push template

| Say | Means | Command |
|-----|--------|---------|
| **Push project** | Save **this game** to GitHub (`origin`) — full repo (`src/`, Product, everything) | `git push origin <branch>` (after commit) |
| **Push template** | Send **kit only** to RBXTemplate as a PR branch | `.\scripts\template-kit.ps1 -PushBack -Topic <x>` (+ `-IncludeMeta` if Kit meta changed) |
| Just **push** | Ambiguous | Agent **must ask**: project or template? |

Never `git push template main` from a game.

### Pull / PushBack script

```powershell
git fetch template
git checkout template/main -- scripts/template-kit.ps1   # optional: refresh tooling first
.\scripts\template-kit.ps1 -Pull
.\scripts\template-kit.ps1 -Pull -IncludeMeta
.\scripts\template-kit.ps1 -PushBack -Topic x
.\scripts\template-kit.ps1 -PushBack -Topic x -IncludeMeta
```

## Related

- [[Kit/Feature/StarterKit/README]] — pillars and lifecycle  
- [[Kit/Feature/StarterKit/StarterKit-Manifest]] — agent `src_roots`  
- [[Kit/Feature/StarterKit/New-Project]] — bootstrap a new game from this template  
- [[Kit/Feature/StarterKit/Maketemplate]] — on-demand “feature into kit” playbook  
- `.cursor/rules/kit/template-kit-sync.mdc` — phrase → Pull / PushBack; bare **push** asks project vs template
- `.cursor/rules/kit/project-folder-map.mdc` — always-on agent map  
- `.cursor/rules/product/` — game-only rules (never PushBack)  
