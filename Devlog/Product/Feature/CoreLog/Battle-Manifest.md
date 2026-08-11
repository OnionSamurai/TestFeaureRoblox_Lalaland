---
title: "Battle — agent manifest"
date: 2026-06-18
feature_area: core-log
doc_type: manifest
status: active
feature_id: battle
work_states: [new-feature, wiring, profile, network, vfx, mocktest]
src_roots:
  - src/server/Battle/
  - src/shared/Battle/
  - src/client/ui/CardHand/
skills:
  always:
    - scope-layer-design
    - repo-folder-map
    - shared-vs-server-security
  new-feature:
    - feature-module-packing
  wiring:
    - remote-networking
    - skill-effect-pipeline
  profile:
    - data-service-profile
    - session-profile-source-of-truth
  network:
    - remote-networking
  vfx:
    - skill-effect-pipeline
    - vfx-broadcast
  mocktest:
    - mocktest-feature-mirror
primary_doc: "[[Card-Summon-Battle-Core]]"
tags:
  - devlog/feature
  - agent/manifest
related:
  - "[[Card-Summon-Battle-Core]]"
  - "[[Battle-Starter-Tuning]]"
  - "[[Summon-Roster-Switching-Rules]]"
  - "[[Guideline/Feature-Manifest-Template]]"
---

# Battle — routing manifest

Agent index only. Design depth: `[[Card-Summon-Battle-Core]]`.

Skill names must exist in `[[Guideline/Guideline-Skills-Registry]]` (architecture / coding-practice) or `features/` README table.

**Typical states:** `profile` when editing `BattleProfile.luau` or session↔profile drift; `wiring` for card play / remotes; `vfx` for skill visuals.
