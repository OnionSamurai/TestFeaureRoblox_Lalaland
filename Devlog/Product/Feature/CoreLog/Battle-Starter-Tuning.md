---
title: "CoreLog — Battle starter tuning (energy, hand, deck draw)"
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

# CoreLog — Battle starter tuning (energy, hand, deck draw)

**Purpose:** Single reference for **default battle open** and **starter pacing** after the design shift to **summon-owned deck rotation** (≥20 cards, ≤3 dup), **summon `handMax` 1–2**, and **combat energy regen** during fights.

**Aligns with:** [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) (draw pile, recycle, hand clip, `effective = f(base, extra)`), [Keypointv1.md](Keypointv1.md) (mock / replication — may lag this doc).

> [!note] Legacy mock
> Current mock may still use **`handMax = 4`**, weighted pools, and dual generators until deck draw migrates. Treat numbers below as **design targets**.

---

## 1. Card source layout (current direction)

| Source | Role | Notes |
|--------|------|--------|
| **Active summon deck** | Only in-fight card source | One **wheel** draws from shuffled **draw pile**; see Core §4 |
| **Bench summons** | Paused piles | Each keeps **draw / discard** progress; no draws until Active |

**Not in v1 design:** separate **player character pool** generator or weighted `{ cardId, weight }` rolls.

Roster: multiple summons per run; **one Active** at a time. Switch = change deck line — [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

---

## 2. Starter numbers (account / battle baseline)

| Stat | Value | Purpose |
|------|-------|---------|
| **Deck size (per summon)** | **≥20** slots | Minimum constructed deck; default curated starter lists |
| **Duplicate cap** | **≤3×** same `cardDefId` | Prevents broken repetition; enables intentional streaks |
| **`handMax` (summon innate)** | **1** or **2** (starter **1** on first pet) | **1** = singles rhythm; **2** = pair / setup+payoff |
| **`cardsPerCycle`** | **= `handMax`** unless authored exception | Draw batch per wheel ready tick |
| **Opening hand** | **Full to `handMax`** (recommended) | Immediate agency; wheel adds pressure after plays |
| **`maxEnergy` (combat)** | **10** | Player sheet; room for finishers |
| **`energy` at battle enter** | **0** (`computeInitialCombatEnergy` v1) | Equipment / bonuses via hook only |
| **Combat regen** | **+1 energy every 2 s** (`regenPeriod = 2`) | **In-fight only** — see §4 |
| **Exploration energy** | **Separate model** | Full between fights on explorer HUD — not combat authority |

**Derived pacing (combat energy)**

- **0 → full (10):** **10** ticks × **2 s** = **20 s** from empty.
- Target band: **~10–20 s** recovery — real-time battler, not frantic (&lt;5 s).

---

## 3. Deck composition (design target, not RNG weights)

Tune **deck lists** so **average card cost (ACC)** and **0-cost count** control burn rate vs **combat energy**:

| Band | Target share (of ~20 slots) | Role |
|------|----------------------------|------|
| **0-cost** | **~3 cards (~15%)** | Play without energy; reduces wheel stall when `handMax = 1` |
| **1–3 cost (low)** | **~10 cards (~50%)** | Main cadence |
| **4–6 (mid)** | **~5 cards (~25%)** | Needs regen windows |
| **7–10 (high)** | **~2 cards (~10%)** | Commitment / finishers |

**Cap-1 summons:** prefer **faster wheel** and slightly more 0–1 cost in default decks.

**Editor tooling:** warn when shuffle could cluster **3× high-cost** back-to-back (bad luck is acceptable; clumps should be rare in authored defaults).

---

## 4. Two energy modes

| Mode | When | Regen | Spent on |
|------|------|-------|----------|
| **Combat energy** | Active battle | **Yes** (+1 / 2 s default) | Playing cards from hand |
| **Exploration energy** | Hub / world / between fights | Roster rules (`explorationEnergy*`) | Non-combat actions — **not** card play |

See [Battle-HP-Bar-UI.md](Battle-HP-Bar-UI.md) for explorer HUD mirror (`applyExplorationPartyMirror`).

---

## 5. Opening hand — authority

- **Server** shuffles Active summon deck → **draw pile** on activate (Core §4.1).
- **Optional opening deal:** draw up to **`handMax`** into hand before first wheel tick.
- Replicated in first snapshot with correct **`seq`**; client does **not** fabricate draws.
- Wheel starts **progress 0** unless mutator pre-arms.

**Target implementation:** pop from draw pile in order; **recycle discard with shuffle** when draw pile empty.

**Legacy mock:** random picks from pool union to fill `handMax` — replace when deck draw lands.

---

## 6. Relation to permanent progression

On summon **base (permanent)** sheet: `handMax` tier, wheel cycle time, deck slot unlocks, signature card tiers.

On player **base:** `maxEnergy`, `regenPeriod`, small account modifiers.

Encounter mutators add **Extra** for one fight. See Core §2.1.

---

## 7. Companion docs

- [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md)  
- [Keypointv1.md](Keypointv1.md)  
- [Progression-Loop-And-Battle-Stacks.md](Progression-Loop-And-Battle-Stacks.md)  
- [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md)

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-06 | Initial: two generators, `handMax` 4, full open hand, energy 3/10, 2 s regen, pool bands, momentum table. |
| 2026-06-19 | **Deck rotation pivot:** summon deck ≥20 / ≤3 dup, `handMax` 1–2, single Active wheel, combat vs exploration energy; pool weight bands → deck composition targets. |
