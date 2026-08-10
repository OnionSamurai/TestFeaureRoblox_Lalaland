---
title: "Dataservice Race Condition"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/economy
packages:
  - profileservice
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/package-docs/profileservice]]"
  - "[[Kit/Feature/Architecture/Data-And-Profile/DataService]]"
---
## Packages in use

> [!abstract]- profileservice
> **Why:** Readiness / timing vs profile load.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/profileservice]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# Dataservice Race Condition

> **Agents:** `@data-service-profile` (readiness rules)

Date: 2026-04-01

---

## Symptom

- On first join, coin label above head sometimes showed `0` even when persisted coin value was not `0`.
- After jump (server mutation + push), label became correct.
- Behavior was intermittent ("sometimes works, sometimes does not").

---

## Root Cause (Pinpoint)

Two timing issues overlapped:

1. **Server readiness race**
   - `GetCoins.OnServerInvoke` was called before `Profiles[player]` existed.
   - Server returned fallback `0` when profile was still loading.
   - This made the client render a false `0`.

2. **Client render race**
   - Client label default text was `0`, so UI showed `0` before first confirmed value.
   - Early state events can arrive before the billboard label exists; without a robust cache/readiness approach, displayed value can be stale.

The key bug was not ProfileService persistence itself.  
It was an **early read before profile readiness + unsafe UI default**.

---

## Why Jump "Fixed" It

- Jump path runs after profile is loaded in normal play timing.
- Server mutates `profile.Data.Coins`, then fires `CoinsUpdated`.
- Client receives push and updates label, replacing incorrect startup value.

---

## Fix Applied

1. **Server (`Coin.luau`)**
   - `GetCoins` now waits for profile readiness (bounded wait) instead of returning immediate `0`.
   - If profile is still unavailable after timeout, returns `nil` instead of fake `0`.

2. **Client (`CoinsUI.luau`)**
   - Default startup label changed to `"..."` (unknown/loading), not `0`.
   - Accept only numeric responses from server.
   - Keep latest known value cache, apply to label only when real value exists.
   - Ignore `nil` responses.

---

## Result

- No false `0` rendered at startup.
- Real `0` still displays correctly when persisted value is truly `0`.
- Startup display becomes deterministic: `...` -> confirmed value.

---

## Preventive Rule

For any persisted data shown on client:

- Never use business-value defaults (`0`, empty inventory count) as loading placeholders.
- Server getters must not return fallback business values before profile readiness.
- Use explicit loading state (`nil` / `"..."`) until first confirmed value.

