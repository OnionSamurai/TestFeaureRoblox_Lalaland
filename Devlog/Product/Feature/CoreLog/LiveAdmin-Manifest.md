---
title: "Live admin — agent manifest"
date: 2026-06-18
feature_area: core-log
doc_type: manifest
status: active
feature_id: live-admin
work_states: [new-feature, wiring, network, ui, mocktest]
src_roots:
  - src/server/bootstrap/LiveAdmin/
  - src/server/config/LiveAdminConfig.luau
  - src/client/ui/LiveAdmin/
  - src/client/bootstrap/LiveAdminBoot.client.luau
  - src/client_mocktest/admin/
  - src/server_mocktest/admin/
skills:
  always:
    - scope-layer-design
    - repo-folder-map
    - shared-vs-server-security
  new-feature:
    - feature-module-packing
  wiring:
    - remote-networking
  network:
    - remote-networking
  ui:
    - roblox-hud-1080p
  mocktest:
    - mocktest-feature-mirror
  profile:
    - data-service-profile
primary_doc: "[[Feature/CoreLog/LiveAdmin]]"
tags:
  - devlog/feature
  - agent/manifest
related:
  - "[[Feature/CoreLog/LiveAdmin]]"
  - "[[Feature/Moocktestlist/Mocktest-Structure]]"
  - "[[Guideline/Feature-Manifest-Template]]"
---

# Live admin — agent manifest

Routing index for **LiveAdmin** (`]` key, production) and **DevAdmin menu** (G, mocktest). Design: `[[Feature/CoreLog/LiveAdmin]]`.
