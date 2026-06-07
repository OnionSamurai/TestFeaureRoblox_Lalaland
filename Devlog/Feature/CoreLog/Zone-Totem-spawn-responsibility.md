---
title: "Zone vs totem — spawn responsibility"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
  - game/monster
packages:
  - janitor
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Spawn lifecycle.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Zone vs totem — spawn responsibility

**Agreed split (feature direction)**

- **Zone** (data under `src/server/Data/Battle/Zone/`, resolved by `ZoneId`): owns **which monsters belong to that zone** (`allowedMonsterIds`), **pack sizing** (`packSizeMin` / `packSizeMax`), caps, radii (`activationDistance`, `engageDistance`, `breakDistance`, `patrolRadius`), and passive/engage spawn policy. The zone **categorizes the monster set** for anything tagged with that zone.

- **Encounter anchor** (`CollectionService` tag **`battleradius`**, `TotemEncounter/*`): **world execution only** — anchor position, optional `TotemSpawnId`, resolving `ZoneId` → `zoneDef`, then **spawning** packs (`PackRuntime.spawn`, `TotemLogic.resolveEncounterForEngage`). Anchors do **not** define their own monster pools per instance; they pick up rules from the linked zone. *(Tag was historically `battle`.)*

**Code touchpoints:** `TotemRegistry.readZoneDefFromTagged`, `PackRuntime.spawn(zoneDef, …)`, `TotemLogic.resolveEncounterForEngage`.
