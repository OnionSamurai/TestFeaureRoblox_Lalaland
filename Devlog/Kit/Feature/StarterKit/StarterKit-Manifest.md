---
title: "Starter Kit — reusable pillars"
date: 2026-06-19
feature_area: starter-kit
doc_type: manifest
status: active
feature_id: starter-kit
work_states: [new-feature, wiring, vfx, ui, profile]
src_roots:
  - vendor/StarterKit/shared/vfx/
  - vendor/StarterKit/shared/Status/
  - vendor/StarterKit/shared/Debug/
  - vendor/StarterKit/shared/config/
  - vendor/StarterKit/shared/Mocktest/
  - vendor/StarterKit/shared/world/
  - vendor/StarterKit/client/vfx/
  - vendor/StarterKit/client/ui/AdminShell/
  - vendor/StarterKit/client/ui/LiveAdmin/
  - vendor/StarterKit/client/bootstrap/
  - vendor/StarterKit/client/world/
  - vendor/StarterKit/server/Remotes/
  - vendor/StarterKit/server/bootstrap/
  - vendor/StarterKit/server/config/
  - vendor/StarterKit/client_mocktest/
  - vendor/StarterKit/server_mocktest/
  - src/server/Main.server.luau
  - src/client/Main.client.luau
  - src/server/config/ProfileConfig.luau
skills:
  always:
    - scope-layer-design
    - feature-module-packing
    - shared-vs-server-security
  vfx:
    - vfx-broadcast
    - vfx-orchestrator-wiring
  ui:
    - ui-class-pipeline
    - studio-scrape-to-ui
    - roblox-hud-1080p
  profile:
    - data-service-profile
primary_doc: "[[Kit/Feature/StarterKit/README]]"
related:
  - "[[Kit/Feature/StarterKit/Folder-Map]]"
  - "[[Kit/Feature/StarterKit/New-Project]]"
  - "[[Kit/Feature/StarterKit/Maketemplate]]"
  - "[[Kit/Sketch/Renew Feature for game For reusesable]]"
  - "[[Kit/Feature/VFX/Vfx-Target-Resolution]]"
  - "[[Kit/Tooling/Gui-Scrape-Workflow]]"
---

# Starter Kit manifest

Agent routing index for this template repo. Not a game feature — the **default project** other games copy from.

**Code boundary:** reusable pillars live under `vendor/StarterKit/`. Game layer is `src/` (Main + ProfileConfig + future systems). Sync with `scripts/template-kit.ps1`.

## Four pillars (from Renew sketch)

1. **VFX** — bundle id → target resolver → client orchestrator playback
2. **UI** — UiClass library + scraper → React data-driven layout (workflow docs + AdminShell kit)
3. **Status** — `StatusEffectStore` + `StatusTags` (stun/bleed/poison/slow/knockback hooks)
4. **Asset IDs** — container id pattern (see `Kit/Sketch/Centralize asset.canvas`); implement per game

## Out of scope (game repos, not kit)

Battle, card hand, summon roster, and game-specific design diary. Those stay in each game’s `src/` / `Devlog/Product/` — never PushBack into the kit.
