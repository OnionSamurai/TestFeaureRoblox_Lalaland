---
title: "Feature manifest — agent routing template"
date: 2026-06-18
feature_area: architecture
doc_type: manifest
status: active
tags:
  - devlog/guideline
  - agent/routing
related:
  - "[[Feature/README]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Guideline/Guideline-Skills-Registry]]"
---

# Feature manifest template

Per-feature **routing index** for `@feature-routing`. Not a design doc — link `primary_doc` for depth.

## When to create

- A feature has stable `src/**` roots and repeat visits
- You want consistent skill invokes (battle, VFX, UI, etc.)

## File naming

`Devlog/Feature/<area>/<FeatureName>-Manifest.md`  
Example: `Devlog/Feature/CoreLog/Battle-Manifest.md`

## YAML (copy and edit)

```yaml
---
title: "<Feature> — agent manifest"
date: YYYY-MM-DD
feature_area: core-log   # architecture | core-log | vfx | mocktest
doc_type: manifest
status: active
feature_id: battle       # short id for chat: Feature: battle
work_states: [new-feature, wiring, profile, network]
src_roots:
  - src/server/Battle/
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
  profile:
    - data-service-profile
    - session-profile-source-of-truth
  vfx:
    - skill-effect-pipeline
    - vfx-broadcast
  network:
    - remote-networking
  ui:
    - roblox-hud-1080p
  mocktest:
    - mocktest-feature-mirror
primary_doc: "[[Card-Summon-Battle-Core]]"
tags:
  - devlog/feature
  - agent/manifest
---
```

## Chat state vocabulary

`new-feature` · `wiring` · `vfx` · `network` · `ui` · `profile` · `mocktest` · `animation` · `idea-only`

Session opener example:

```text
State: profile | Feature: battle
Fix active summon id drift in BattleProfile
```

## Maintenance

- Update `src_roots` when folders move
- Add `skills.<state>` when a domain skill applies — architecture/coding-practice names must appear in `[[Guideline/Guideline-Skills-Registry]]`
- Keep `primary_doc` as the single deep design entry
- On rename: run `@guideline-skills-sync` and grep manifests for old skill names
