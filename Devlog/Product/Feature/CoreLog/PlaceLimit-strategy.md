---
title: "PlaceLimit strategy"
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
  - sift
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Battle modules.

> [!abstract]- sift
> **Why:** Set-style caps.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# PlaceLimit strategy

Purpose: define a production-safe strategy for place-size limits, runtime asset loading, and smooth UX for inventory/cards/summons at scale (200+ assets).

## Problem framing

- Place file size limit and runtime load smoothness are different constraints.
- Moving models between `ReplicatedStorage` and `ServerStorage` changes replication behavior, not place file size contribution.
- Full lazy loading at encounter time can cause first-use stutter (model pop-in, animation delay, VFX delay).
- Full preload at join can cause long startup and memory/network spikes.

## Key principles

1. Use hybrid loading (core-on-join + predictive preload + lazy background fill).
2. Gate visible spawn on required asset readiness only.
3. Keep UI non-blocking with explicit placeholder/fallback states.
4. Batch + prioritize requests to avoid frame hitches.
5. Never hard-lock gameplay due to asset timeout.

## Place limit vs runtime limits

### Place-size limit

- Place-size concerns are about content saved in the place data.
- `Workspace`, `ReplicatedStorage`, and `ServerStorage` content all contribute to saved place size.
- Changing container alone is not a solution for place-size overflow.

### Runtime replication/memory

- `ReplicatedStorage` content is available to clients and can increase client load footprint.
- `ServerStorage` content is server-only until explicitly spawned/replicated.
- Container choice is a runtime/network optimization, not a place-size reduction.

## Asset packaging strategy

- Prefer reusable assets referenced by IDs (`MeshId`, texture IDs, animation IDs, sound IDs) over unique embedded duplicates.
- Use modular composition (shared base rigs + variant attachments/materials) instead of unique full models per unit.
- Keep inactive heavy templates server-side; replicate only what is needed for active gameplay.

## Unified readiness model

Use one shared asset state machine:

- `Queued`
- `Loading`
- `Ready`
- `Failed`
- `Stale` (optional, for version mismatch)

Use one slot/presenter state model:

- `Placeholder`
- `Loading`
- `Resolved`
- `Fallback`

Rule: visible gameplay spawn requires all required assets in `Ready`.

## Required vs optional assets

Define required bundle per summon/card presentation:

- Required: monster model, first-use animations (`idle`, first actionable cast), critical first-hit VFX/SFX.
- Optional: cosmetic variants, rare/emote effects, secondary flair.

Only required assets block visible spawn.

## Inventory/cards/summons behavior contract

For 200+ player inventory entries:

- Render all slots immediately with placeholder.
- Load visible viewport assets first.
- Replace placeholder only when that specific asset is `Ready`.
- If load fails or times out, show fallback icon/model and continue background retries.
- Do not block entire inventory panel for single asset failures.

## Preload timing strategy

### On player join

- Preload only global/common essentials (core UI icons, shared rig assets, common battle VFX/SFX, first-use animation set).

### On zone/encounter approach (predictive window)

- Preload likely next enemies/summons/cards 5-15s before possible use.

### On active use

- If required bundle is ready: spawn/show immediately.
- If not ready: keep in pending queue (or hidden staging) until ready.
- If timeout reached: use fallback presentation and continue background loading.

## Queueing and performance rules

- Concurrency cap: low fixed parallelism (for example 4-8 active loads).
- Batch size: small groups (for example 10-20) to avoid spikes.
- Priority order:
  1. currently visible inventory slots
  2. near-viewport entries
  3. next predicted encounter assets
  4. background completion for remaining catalog
- Keep short-lived cache for recently used assets and evict low-priority stale entries.

## Failure and timeout policy

- Retry failed loads with bounded exponential backoff.
- Maintain deterministic timeout for required bundle gating.
- On timeout, degrade gracefully (fallback icon/model/animation), never stall battle flow.
- Emit telemetry/log markers for failed assets and timeout frequency to tune priorities.

## Suggested implementation boundaries

- Client `AssetLoadService`
  - request/register by asset key
  - subscribe to state transitions
  - batch prefetch with priority
  - bounded retries + timeout + cache eviction
- UI presenters (inventory/card slot)
  - stateless rendering from slot state (`Placeholder`, `Resolved`, `Fallback`)
- Summon spawn gate
  - checks required bundle readiness before visible spawn
  - fallback path if timeout

## Team rule to preserve quality

No asset-dependent object (summon, card visual, inventory thumbnail) should appear as half-loaded content. It must render as one of:

- intentional placeholder,
- fully ready asset,
- intentional fallback.

This keeps player perception stable even with very large inventories and dynamic encounter loading.

