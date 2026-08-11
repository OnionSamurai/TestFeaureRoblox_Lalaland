---
title: "CoreLog — battle / card / summon"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
packages: []
related:
  - "[[Feature/README]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
---

# CoreLog

Design notes for the **core card / summon / battle** loop (generation, hand, energy, sheets, card runtime, networking).

**Main document:** [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md)

**Companion:**

- [Hand-Drag-And-Card-Add.md](Hand-Drag-And-Card-Add.md) — drag / hover / hand mutations during drag; adding cards + draw animation; dynamic hand cap notes.
- [Keypointv1.md](Keypointv1.md) — **Version 1** battle-mock scope, remotes/snapshot summary, accepted risks, and real-testing success criteria.
- [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md) — authoritative v1 rules for multi-summon run roster, single active summon, switch cost/cooldown, owner-bound card dormancy, and cast-lock redirect.
- [Summon-Roster-Implementation-Roadmap.md](Summon-Roster-Implementation-Roadmap.md) — phased long-term plan for shipping 3-summon switching first, then inventory/card/summon/skill synchronization.
- [Battle-HP-Bar-UI.md](Battle-HP-Bar-UI.md) — battle **player HP plate vs summon strip** data, **`HandChrome` / `HudBattleDesignCanvas`**, scrape keys; world monster HUD distinction.
- [Upgrade-System.md](Upgrade-System.md) — **Summoner Forge** hub, four upgrade lanes (summon / gear / deck / hunt), shared currency ladder, v1 scope, data-driven catalog shape.
- [Chronicled-Banner-Gacha-Mechanics.md](Chronicled-Banner-Gacha-Mechanics.md) — **Chronicled Banner** (target summon or equipment), Charted Path, 50/50 + Chart Point guarantee, pity carry, sub-reward pools, payout charts; idea-refiner scorecard.
- [PlaceLimit-strategy.md](PlaceLimit-strategy.md) — place-size vs runtime constraints, hybrid loading, readiness states, queue/priority rules for 200+ assets.
- [Asset-Batch-Architecture.md](Asset-Batch-Architecture.md) — batch **policies** (CORE / PROFILE / EVENT-ZONE), queue rules, anti-misload invariants.
- [Asset-Manager-Spec.md](Asset-Manager-Spec.md) — **Asset Manager** implementation: defs as catalog, triggers → resolver → `AssetLoadService`, tracking, project layout, scale authoring (200 summons / 100 cards), FAQ. Companion skill: `asset-batch-assignment`.
- [Monster-Static-Model-Loop-Study.md](Monster-Static-Model-Loop-Study.md) — **potential** horde visual: static 3D pose loops vs bone rigs vs 2D billboard; clone/frame instance math; object pooling between waves.

**Equipment:**

- [Equipment/README.md](Equipment/README.md) — equipment CoreLog index (grip, attach, summoner gear visuals).
- [Equipment/Gripping-System.md](Equipment/Gripping-System.md) — **gripping system**: `PivotBone` / `WeaponBone`, Motor6D snap, Blender ↔ Studio slash sync, swappable weapon contract, planned `src/` layout.
- [Equipment/Custom-Equipment-Pipeline-Study.md](Equipment/Custom-Equipment-Pipeline-Study.md) — **custom equip pipeline study**: Sketch L-key test, `Special/SetN`, mesh vs rigged snap, slot/dual-sword Q&A, implemented modules, open work.

Add new CoreLog entries here as separate `.md` files and link them from this README if the feature splits further.
