---
title: "Summon Roster and Switching Rules (v1)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/summon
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
> **Why:** Switch input cleanup.

> [!abstract]- react
> **Why:** Roster UI.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Summon Roster and Switching Rules (v1)

Purpose: lock a low-chaos, high-clarity ruleset for carrying multiple summons per run while keeping battle targeting and hand behavior deterministic.

Status: **authoritative v1 rules** for run-level summon roster, in-battle active slot switching, owner-bound card behavior, and enemy target handling during switch windows.

---

## 1) Core model

### 1.1 Roster + Active Slot

- Player carries a **run roster** (example: up to 3 summons).
- Only **1 summon is Active** in battle at any moment.
- Other summons are **Bench** and are not normal direct targets.

Design intent:
- keep build variety at run level,
- avoid multi-active targeting explosion in v1.

### 1.2 Targetability baseline

- Enemies target **Active summon first** by default.
- If no valid Active summon, fallback to **player**.
- Bench summons are untargetable unless a specific enemy rule says otherwise.

---

## 2) Switching contract

### 2.1 Switch constraints (anti-abuse)

- Switching has a **cost** (resource or card tax).
- Switching has a **cooldown** (global or per-summon lockout).
- Optional: deny switch during specific hard-lock enemy telegraphs.

Reason: prevent "free escape every cast" loops.

### 2.2 Switch state transition

When switching from summon A to summon B:
1. A leaves Active state and enters Bench.
2. B becomes Active.
3. Targeting and hand rules resolve immediately using sections 3 and 4 below.

---

## 3) Card ownership rules

### 3.1 Owner-bound cards

- Cards can be tagged with `ownerSummonId`.
- If owner summon is not Active, owner-bound cards are not normally playable.

### 3.2 On-switch hand behavior (v1 default)

When summon A is benched:
- A-owned cards in hand become **Dormant** (greyed, unplayable).
- Neutral/non-owner cards stay playable.

Optional economy variant (future):
- Instead of Dormant, benched-owner cards can be converted to partial refund or redraw.

### 3.3 No ambiguous stickiness

- "Card stays in hand and still acts as full-power A card while A is benched" is disallowed by default.
- Any exception must be explicit card text.

---

## 4) Enemy attack behavior during switches

### 4.1 Cast-lock targeting

- Enemy attack target is **locked at cast start**.
- If locked target becomes invalid before hit resolution (switch, death, phase change), resolve by redirect rules.

### 4.2 Redirect priority (v1 default)

If original locked target is invalid at hit time:
1. Redirect to current valid **Active summon**.
2. Else redirect to **player**.
3. Else miss only if the skill explicitly requires original target persistence.

Rule: attacks are **not null by default**.

### 4.3 Null-hit policy

- Null outcome is rare and explicit-only.
- Never use implicit null as side effect of switching.

---

## 5) UX and readability rules

- Show Active vs Bench clearly in battle HUD.
- Show Dormant card state clearly (lock/grey and reason text).
- Telegraph switch cooldown and cost.
- For redirected enemy attacks, optionally show short combat-log reason (example: "Target switched; redirected to Active summon").

---

## 6) Data and implementation checklist (v1)

Required fields:
- Summon runtime state: `roster`, `activeSummonId`, bench flags.
- Card instance: optional `ownerSummonId`, `isDormant`.
- Enemy cast state: `lockedTarget`, cast timestamp, redirect resolution.
- Switch runtime: last switch time, cooldown, switch cost result.

Server-authoritative systems:
- Active-slot validation and switch gating.
- Dormant-card legality checks on play.
- Cast-lock and redirect resolution.

Client responsibilities:
- clear state presentation only; no authority over legality.

---

## 7) Scope boundaries

Included in v1:
- multi-summon roster per run,
- single Active slot in battle,
- switch gating,
- owner-bound dormant cards,
- cast-lock + redirect.

Deferred to v2+:
- fully independent multi-active summon targeting,
- dynamic per-entity aggro simulation,
- complex chain redirects and intercept stacks.

---

## 8) Override statement

When older docs imply ambiguous or conflicting behavior, this document overrides:
- attack becoming null on switch by default,
- owner-bound card full playability while owner is benched,
- free/no-cost/no-cooldown switching loops,
- multi-active summon assumptions in v1 baseline.

Use this file as the source of truth for roster/switch/card-target interaction until replaced by a newer explicit spec.
