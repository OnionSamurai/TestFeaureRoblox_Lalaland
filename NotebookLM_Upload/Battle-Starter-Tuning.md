---
title: "CoreLog — Battle starter tuning (energy, hand, generators)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
packages:
  - flipper
  - janitor
  - react
  - sift
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Battle/session/UI teardown.

> [!abstract]- react
> **Why:** Battle HUD / hand.

> [!abstract]- flipper
> **Why:** Card motion.

> [!abstract]- sift
> **Why:** `BattleSession` set helpers.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# CoreLog — Battle starter tuning (energy, hand, generators)

**Purpose:** Single reference for **default battle open** and **starter pacing** after the design shift to **two card sources** (player **character pool** + **summon pet pool**), smaller hand, and **10-cap energy** with **slower, readable regen**.

**Aligns with:** [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) (hand clip, wheels, `effective = f(base, extra)`), [Keypointv1.md](Keypointv1.md) (mock / replication).

---

## 1. Generator layout (current direction)

| Source | Role | Notes |
|--------|------|--------|
| **Character pool** | Player identity — sustain, guards, pivots, generic kit | One generator wheel in UI |
| **Summon pet pool** | Signature pressure — themed attacks, setup, ultimate-adjacent | One generator wheel in UI (from the current **Active summon** only) |

**Delivery:** same rules as multi-generator hand pipeline: **hand cap clips** `min(N, S)`; when both are **armed** and a slot opens, **server-defined order** (e.g. `readyCompletedAt`, or fixed priority **Character → Pet** / reverse — document one rule in session code). Mock uses **round-robin** on `deliveryTurnOrder`.

Roster note: players may carry multiple summons per run, but v1 battle uses a single Active summon at a time. See [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

---

## 2. Starter numbers (account / battle baseline)

These are the **default** values for new players or “starter” encounter tuning unless designers override per fight.

| Stat | Value | Purpose |
|------|-------|---------|
| **`handMax`** (base) | **4** | Tighter hand → stronger **clog/burn** tension; pairs with pool cost spread |
| **Opening hand** | **Full** (`handMax` cards) | Immediate options; wheels still add pressure once player burns slots |
| **`maxEnergy`** | **10** | Room for **7–10 cost** finishers later; long climb from low start |
| **`energy` at battle enter** | **0** (`computeInitialCombatEnergy` v1) | First-release “empty field”; future equipment / summon innate bonuses live in that hook only |
| **Explorer HUD energy (not combat)** | Shows **full** between fights | Driven by roster **`explorationEnergy*`** + `applyExplorationPartyMirror` (see **`Battle-HP-Bar-UI`** core log) |
| **Regen** | **+1 energy every 2 s** (`regenPeriod = 2`) | See §4 for momentum |

**Derived pacing**

- **0 → full (10)** from empty: **10** ticks × **2 s** = **20 s** (combat start at 0 v1).
- That sits in the **“real-time battler / strategic”** band (~10–15 s to recover from empty to full), not chaotic (&lt;5 s).

---

## 3. Pool cost spread (design target, not only mock)

Card pools should be weighted so **average card cost (ACC)** and **0-cost share** control **burn rate** vs **energy**:

| Band | Target share (pool weight) | Role |
|------|----------------------------|------|
| **0-cost** | **~15%** | Hand **burn** without energy; reduces wheel stalls when `handMax` is small |
| **1–3 cost (low)** | **~50%** | Sustain — main cadence |
| **4–6 (mid)** | **~25%** | Pivot — needs several seconds of regen |
| **7–10 (high)** | **~10%** | Finisher — **momentum reset**, high commitment |

**Character** vs **pet** pools may use **different** ACC targets (e.g. pet slightly higher for “moments”), provided combined generation does not permanently **clog** a hand of 4.

---

## 4. Momentum stress (how to read regen + ACC)

| Regen (0→max) | Feel |
|-----------------|------|
| **&lt; ~5 s** | Very chaotic; poor fit for `handMax = 4` unless 0-cost is huge |
| **~10–15 s** | **Target band** for starter — matches **2 s/tick** and **max 10** |
| **&gt; ~20 s** | Sluggish; more 0–1 cost or faster regen |

| ACC (rough) | Feel |
|-------------|------|
| **~1.5–2.0** | Action-leaning |
| **~2.0–2.8** | Hybrid RT battler (good default to sketch) |
| **~4.0–5.0** | Heavy strategy; long waits between plays |

---

## 5. Opening hand — authority

- **Server** deals opening cards at **session start** from a **defined distribution** (e.g. uniform roll from union of legal def ids for this encounter, or weighted table per content).
- Replicated in first snapshot with correct **`seq`**; client does **not** fabricate opening draws.
- After open, **generators** behave as usual (progress from **0**, not pre-armed unless a designer wants a “double tempo” tutorial).

**Mock implementation:** fill to `handMax` with random picks from the **union** of generator pool ids for that session.

---

## 6. Relation to permanent progression

`baseHandMax`, `maxEnergy`, `regenPeriod`, and pool weights are **Base (permanent)** fields on sheets; encounter mutators add **Extra** for one fight. See Core §2.1.

---

## 7. Companion docs

- [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md)  
- [Keypointv1.md](Keypointv1.md)  
- [Progression-Loop-And-Battle-Stacks.md](Progression-Loop-And-Battle-Stacks.md) — composition wording may say “loadout” instead of fixed triple-summon.

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-06 | Initial: two generators, `handMax` 4, full open hand, energy 3/10, 2 s regen, pool bands, momentum table. |
