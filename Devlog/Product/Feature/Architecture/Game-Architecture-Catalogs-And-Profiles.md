---
title: "Game Architecture Guideline: Catalogs and Player Battle Profile"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/architecture
  - game/battle
  - game/profile
packages:
  - profileservice
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
  - "[[Tooling/package-docs/profileservice]]"
---
## Packages in use

> [!abstract]- profileservice
> **Why:** Player profile + catalog boundary.

Index: **`[[Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Tooling/package-docs/profileservice]] · index: [[Tooling/package-docs/PACKAGES_OVERVIEW]]
# Game Architecture Guideline: Catalogs and Player Battle Profile

## Purpose

This guideline defines a broad, reusable architecture for feature projects:

- **Server authoritative gameplay**
- **Catalog-driven content**
- **Profile-driven player state**
- **Client as view/input layer**

Use this as a baseline for new projects, even when most systems are still empty.

---

## Core Architecture Layers

### 1) Data Catalog Layer (Server Data Definitions)

Catalog modules expose static game content by id:

- `CardCatalog`
- `SummonCatalog`
- (and similarly: monster, spell, equipment, modifier catalogs)

Catalog responsibilities:

- map `id -> definition`
- expose `allDefIds()` / `allIds()`
- never hold per-player runtime state

Catalogs should be backed by `src/server/Data/...` registry modules.

### 2) Player Profile Layer (Persistent Player State)

`PlayerProfileSheet` is the battle-facing projection of player profile data:

- loadout (equipment, active summon, owned cards, pool choices)
- persistent battle state (for example current/max battle HP)
- defaults for missing keys

Profile responsibilities:

- persist player progression and owned data
- restore state across sessions
- provide defaults through a stable template

### 3) Runtime Session Layer (Battle Loop)

Battle session modules (e.g. `BattleSessionMock`) are transient runtime systems:

- consume catalogs + resolved player profile sheet
- apply combat rules and generator rules
- produce snapshots for clients
- end/cleanup session state cleanly

Runtime responsibilities:

- deterministic game rules on server
- mutate runtime values only for active sessions
- write back only intended persistent fields at session end

### 4) Networking Layer (Server -> Client)

A network orchestrator (e.g. `BattleNetwork`) should:

- validate and route remote calls
- create/join/end sessions
- replicate snapshots (`BattleStateUpdated`)
- emit lifecycle events (`BattleSessionEnded`)

Network responsibilities:

- authoritative flow control
- anti-spam / validation guards
- no UI logic

### 5) Client Presentation Layer

Client store + UI modules should:

- subscribe to server snapshots
- render battle HUD/hand/encounter state
- send explicit intent events (enter, exit, play card, cast spell)

Client responsibilities:

- presentation and input only
- never become source of truth for game outcomes

---

## Naming Guideline

Prefer names that represent production purpose, not prototype history.

Recommended names:

- `PlayerProfileSheet` (instead of `MockPlayerSheet`)
- `CardCatalog` (instead of `MockCardCatalog`)
- `SummonCatalog` (instead of mock/prototype summon helpers)

Rules:

- avoid `Mock*` for modules used in real runtime flow
- use `*Catalog` for static content lookup modules
- use `*Profile*` / `*Sheet` for resolved player state snapshots
- use `*Session*` for ephemeral runtime objects

---

## Data Flow (Server and Client)

1. Server loads player profile.
2. Server resolves `PlayerProfileSheet` using defaults + profile overrides.
3. Server session uses catalogs + sheet to build runtime state.
4. Server sends snapshots to client.
5. Client renders and sends input intents.
6. Server applies rules and updates runtime state.
7. On exit/end, server writes intended persistent fields back to profile.

This separation keeps each layer focused and reduces coupling.

---

## Scaling Pattern for New Features

When adding a new feature (status effects, classes, item sets, parties):

1. Add new static definitions in server `Data` + registry.
2. Expose a catalog accessor module.
3. Extend profile schema for persistent player-owned state only.
4. Extend session runtime for temporary combat/application rules.
5. Replicate minimal snapshot payload required by UI.
6. Keep client stateless beyond view-store concerns.

---

## Practical Checklist

- Catalog ids are unique and validated at server boot.
- Profile defaults reconcile safely (missing keys do not break runtime).
- Session end writes back only intended persistent fields.
- Remote handlers validate payload types and membership/session ownership.
- UI never assumes local data authority over server state.

---

## Notes for Empty Projects

For an empty project, start with skeletons:

- `CardCatalog` + `SummonCatalog` with empty registry arrays
- `PlayerProfileSheet.DEFAULT` with minimal combat defaults
- one session module with a tiny state payload
- one client HUD that renders only snapshot text

Then grow each layer independently while preserving boundaries above.
