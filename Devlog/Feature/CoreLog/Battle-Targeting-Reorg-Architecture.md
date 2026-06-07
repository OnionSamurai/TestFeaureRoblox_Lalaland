---
title: "Battle Targeting Reorg Architecture"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
packages:
  - janitor
  - react
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Client listener cleanup.

> [!abstract]- react
> **Why:** `CardHand` / targeting UX.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Battle Targeting Reorg Architecture

Purpose: document component mapping, feature responsibilities, and the layered flow for battle targeting (`Enemies`, `Allies`, `Self`, `Free`) with strict server authority and VFX bridge routing.

## Goals

- Support mixed target cards (example: `Self+Allies`) without script explosion.
- Keep targeting validation authoritative on server.
- Keep gameplay target resolution separate from VFX placement/follow logic.
- Maintain temporary compatibility bridges for legacy payloads during migration only; target-id payload is the design baseline.

## Layered architecture (high-level)

1. Client hand drag/release builds a structured target request.
2. Server normalizes and validates request by session + card allowed modes.
3. Server resolves one normalized gameplay target context.
4. Skill/effect pipeline receives resolved context.
5. VFX payload receives resolved context and picks concrete spawn destination.
6. Shared VFX orchestrators handle clone/play/follow behavior.

## Component mapping

### 1) Client targeting input and UX

- `src/client/ui/CardHand/HandApp.luau`
  - Drag hover + release gating.
  - Reads `card.targetMode` and converts it into allowed selection kinds.
  - Builds structured `BattlePlayCard` payload:
    - `selectionKind = enemy | ally | self | free`
    - `enemyTargetId` / `allyUserId`
    - `freeOrigin` / `freeDirection` (for free-cast directional intent)
  - Applies highlight rules:
    - Enemy hover: red target feedback.
    - Ally hover: green target feedback.
    - Strict-hover mixed mode: no implicit fallback when ally hover is required.

- `src/client/ui/CardHand/HandSessionStore.luau`
  - Stores `allyUserIds` and `allyUserIdSet` from server snapshot.
  - Exposes ally membership to client hover gating.
  - Stores per-card `targetMode` replicated from server card snapshot.

### 2) Server authoritative gameplay targeting

- `src/server/Battle/BattleNetwork.luau`
  - Entry boundary for `BattlePlayCard`.
  - Normalizes payload (legacy string or structured table).
  - Passes player/session participant context to battle session.
  - Builds participant-aware snapshots including `allyUserIds`.

- `src/server/Battle/Targeting/TargetResolver.luau`
  - Authoritative resolver for gameplay target classes:
    - `enemy`
    - `ally`
    - `self`
    - `free`
  - Validates:
    - enemy exists and alive
    - ally is party/session-valid participant
    - self resolution
    - free directional payload sanity
  - Produces normalized `resolvedTargetContext`.

- `src/server/Battle/BattleSession.luau`
  - Parses card `targetMode` into `allowKinds` gating.
  - Applies resolver before card execution.
  - Non-skill cards remain enemy-only.
  - Skill cards receive resolved context for gameplay + VFX bridge.

### 3) Skill/VFX bridge and destination resolution

- `src/server/Battle/SkillManager.luau`
  - Passes `resolvedTargetContext` into skill executor/effects.

- `src/server/Battle/SkillSystem/Effects/play_vfx.luau`
  - Emits VFX payload with resolved target metadata:
    - `resolvedTargetKind`
    - `resolvedAllyUserId`
    - `resolvedEnemyTargetId`
    - free-cast vectors/range

- `src/client/ui/CardHand/BattleSkillVfxClient.luau`
  - Converts resolved target metadata to concrete `spawnCFrame`:
    - ally/self -> target character HRP
    - enemy -> encounter host/adornee
    - free -> ray endpoint in world
  - Dispatches to `VfxManager`.

- `src/shared/vfx/VFXcontroller/TargetResolver.luau`
  - Keeps responsibility as VFX follow/spawn helper.
  - Not used as gameplay legality resolver.

## Data contract summary

### Card metadata (server authored)

- `targetMode` on card definition and replicated card snapshot.
- Example:
  - `Self+Allies`
  - `Enemies`
  - `Self`
  - `Free`

### Play request payload (client -> server)

- Legacy (migration-only): `"enemyTargetIdString"` (deprecated for design discussions)
- Structured:
  - `selectionKind`
  - `enemyTargetId?`
  - `allyUserId?`
  - `freeOrigin?`
  - `freeDirection?`
  - `freeRange?`

### Battle snapshot (server -> client)

- `allyUserIds` for local hover legality checks.
- Card rows include `targetMode`.

## Rules for mixed target modes

Current locked behavior:

- `Self+Allies` uses strict hover behavior.
- If hovering valid ally on release -> ally target.
- If not hovering valid ally -> no auto-fallback to self.
- Server still re-validates all payload fields before resolve.

## Summon switch and enemy cast targeting (v1 contract)

Cross-spec source: [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

- Enemy cast target is locked at cast start.
- If locked target becomes invalid before resolution (switch/death/phase), server redirects by priority:
  1. current valid active summon,
  2. player,
  3. miss only for explicit skills that require original target persistence.
- Null-by-default outcomes on switch are disallowed.
- Bench summons are non-targetable by default unless a specific rule/skill says otherwise.

## Dev-only mocktest: world tag `ally`

Isolated under `src/client_mocktest` / `src/server_mocktest` (omitted from `production.project.json`). Not part of shared payload schema.

- Tag a world part/model with CollectionService tag **`ally`** (singular).
- Client: `HandApp` falls back through `AllyTaggedSummonPickClient` (production) after `ClientTargetSystem.resolveAllyOrFriendlySummonUnderMouse`; smooth summon clones carry `ally` + `SummonEntityId` from `SummonVisualSmoother`.
- Payload: normal ally fields — `allyUserId` = local player (self-proxy), `allyIsHumanoid = false`, `allyWorldCenter` from the tagged instance.
- Server: `TargetResolver.resolve` handles ally payloads with `summonEntityId` (and passes through `allyWorldCenter` for VFX when present). No mocktest fallback on `BattleSession`.

Notes:

- No `mocktest*` fields on the wire; prod builds without Mocktest folders never load the mocktest modules, so this path does not exist there.
- Permanent ally validation (party + session participants) stays in `TargetResolver` for real ally targets.

## Production friendly summon (battle unit)

**Status (2026-04-18):** implemented for **ally heals** on **server-owned summon HP** (not mocktest).

- **Wire:** `selectionKind = "ally"` plus optional **`summonEntityId`** (and `allyUserId` = summon owner for VFX / consistency). No mocktest-only fields.
- **Client pick:** `ClientTargetSystem.resolveFriendlySummonUnderMouse` — CollectionService tag **`summon`**, attributes `SummonEntityId` / `SummonOwnerUserId`; allowed ids from `HandSessionStore` **`summonHealIdSet`** (local player + party `allyUserIds` owners).
- **Server:** `TargetResolver.resolveAlly` — if `summonEntityId` set, validate `session.summonById`, owner allowed (solo = self; party = participant set). `StateManager.applyHealToResolvedTarget` applies flat heal to summon row.
- **Docs:** gaps and file map live under **[Card-Summon-Battle-Core.md §2.6](Card-Summon-Battle-Core.md)** (party multi-summon spawn, damage to summon, real rig, etc.).

## Security and authority notes

- Client payload is considered untrusted intent only.
- Server recomputes legality from session state + participant set.
- Party/session boundaries for ally targeting are enforced server-side.
- Invalid or tampered payload is rejected before effect execution.

## Why this split

- Keeps gameplay targeting deterministic and secure.
- Prevents conflict between gameplay target classes and VFX resolver modes.
- Allows new target modes to scale via handlers in one server resolver.
- Avoids 4x3 script duplication; one resolver per layer is enough.

## Deprecation note

For product/design decisions, do not use legacy string-target behavior as an active rule.  
Authoritative direction is stable target ids + server registry validation, plus roster/switching constraints in [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

