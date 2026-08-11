---
title: "Chronicled Banner — Target Summon / Equipment Gacha"
date: 2026-06-19
feature_area: core-log
doc_type: design
status: draft
tags:
  - devlog/feature
  - devlog/core-log
  - game/monetization
  - game/summon
packages: []
related:
  - "[[Feature/CoreLog/Game-Design]]"
  - "[[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]]"
  - "[[Feature/CoreLog/Upgrade-System]]"
  - "[[Feature/CoreLog/Idearefiner]]"
  - "[[Feature/README]]"
---

# Chronicled Banner — Target Summon / Equipment Gacha

Purpose: document a **cyclical mega-pool banner** (inspired by Genshin Impact *Chronicled Wish*) for **Greatest Summoner** — player picks a **target 5★ summon** or **target 5★ equipment**, pulls from a large rerun pool, and chases guarantees without standard-banner trash on a 50/50 loss.

**Reference:** [HoYoLAB — Chronicled Wish Rules & FAQ](https://www.hoyolab.com/article/25616093) (official, v4.5+). Rates table: [Genshin Wiki — Chronicled Wish](https://genshin-impact.fandom.com/wiki/Chronicled_Wish).

**Companion guardrails:** [[Feature/CoreLog/Game-Design]] §5 acquisition paths, §11 monetization; [[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]] §3.4 anti-frustration.

---

## 1) Product mapping (Genshin → Greatest Summoner)

| Genshin term | Our term | Notes |
|--------------|----------|-------|
| Chronicled Wish | **Chronicled Banner** | Rare, rotating mega-pool event |
| Intertwined Fate | **Premium Contract** (name TBD) | Event-only pull currency |
| Chronicled Path | **Charted Path** | Pre-pull target selection |
| Designated Item | **Target** — one **5★ Summon** *or* **5★ Equipment** | Mandatory before first pull |
| Fate Point (max 1) | **Chart Point** (max 1) | Lose 50/50 → +1; next 5★ = 100% target |
| Featured 4★ pool | **Sub-rewards (4★)** | Older strong summons + signature gear |
| 3★ weapons | **Sub-rewards (3★)** | Filler → **Stardust** / duplicate tokens |
| Wish pity (90) | **5★ pity counter** | Carries across Chronicled rotations |
| Fate Points expire | **Chart Points expire** | **Do not** carry when banner ends |

---

## 2) Core rules (authoritative)

### 2.1 Charted Path (choose before you pull)

Before the first pull on a Chronicled Banner, the player **must** chart a path:

1. **Summon path** — pick one **5★ summon** from the banner list.
   - Every **5★** result on this banner is a **summon** (never equipment).
2. **Equipment path** — pick one **5★ equipment** (Staff / Hat / Cloak tier) from the list.
   - Every **5★** result is **equipment** (never a summon).

> [!warning] Path lock UX
> Show path + target clearly in UI. Changing target **resets Chart Points to 0** (same as obtaining the target).

### 2.2 Base rates (per pull)

Official Chronicled Wish table (use as v1 baseline until we tune):

| Rarity | Base rate | Average rate (incl. pity) |
|--------|-----------|---------------------------|
| **5★** | 0.600% | ~1.600% |
| **4★** | 5.100% | ~13.000% |
| **3★** | 94.300% | ~85.400% |

### 2.3 Hard guarantees

| Guarantee | Rule |
|-----------|------|
| **5★ hard pity** | **90 pulls** without 5★ → next pull is **guaranteed 5★** |
| **4★+ soft window** | **Every 10 pulls** → at least one **4★ or above** |
| **5★ target 50/50** | On any 5★: **50%** = your target; **50%** = another **featured 5★ from the same banner pool** (same path: summon *or* equipment) |
| **Chart Point guarantee** | After losing 50/50 you hold **1 Chart Point** (max). **Next 5★** = **100%** your target; Chart Point resets to 0 |

**Critical difference from standard banner:** losing 50/50 gives a **featured pool 5★**, not a random permanent/standard item.

### 2.4 What carries vs what expires

```mermaid
stateDiagram-v2
    direction LR
    [*] --> BannerActive: Banner opens
    BannerActive --> BannerActive: Pull (pity++)
    BannerActive --> HasChartPoint: Lose 5★ 50/50
    HasChartPoint --> BannerActive: Pull (no 5★ yet)
    HasChartPoint --> GotTarget: Next 5★ (100% target)
    GotTarget --> BannerActive: Chart Point = 0
    BannerActive --> BannerEnded: Event timer ends
    HasChartPoint --> BannerEnded: Event timer ends
    BannerEnded --> NextBanner: New Chronicled rotation
    note right of BannerEnded
        Pity counter CARRIES
        Chart Points VANISH
    end note
    NextBanner --> BannerActive: Player re-charts path
```

| State | Carries to next Chronicled Banner? |
|-------|-------------------------------------|
| Pulls since last 5★ (pity) | **Yes** — independent from other banner types |
| Chart Points | **No** — reset to 0 when banner ends |
| Target selection | **No** — must pick again each rotation |
| Premium Contract balance | **Yes** (wallet) |

> [!danger] The spend trap (design intent)
> Lose 50/50 at pull 85, earn 1 Chart Point, banner ends before your next 5★ → **Chart Point is lost forever**. Community guidance: only commit if you can fund **~180 pulls** (worst-case guarantee) before expiry.

---

## 3) Pull resolution flow

```mermaid
flowchart TD
    A[Spend 1 Premium Contract] --> B{10-pull since last 4★+?}
    B -->|No| C[Roll rarity table]
    B -->|Yes at 10| D[Force 4★ or above roll]
    C --> E{5★ pity >= 90?}
    E -->|Yes| F[Force 5★ roll]
    E -->|No| G[Normal roll: 0.6% / 5.1% / 94.3%]
    D --> H{Result tier}
    F --> H
    G --> H
    H -->|3★| I[Sub-reward filler + Stardust]
    H -->|4★| J[Featured 4★ summon or equipment]
    H -->|5★| K{Chart Point == 1?}
    K -->|Yes| L[100% Target 5★]
    K -->|No| M{50/50 roll}
    M -->|Win| L
    M -->|Lose| N[Other featured 5★ from pool]
    N --> O[Chart Point = 1]
    L --> P[Chart Point = 0]
    L --> Q[Reset 5★ pity counter]
    N --> Q
    J --> R[Reset 4★ window counter]
    I --> S[Increment pity counters]
```

---

## 4) Sub-rewards (why pulls rarely feel like total trash)

While chasing a 5★ target, **most pulls** are not blank:

| Tier | Role | Player value |
|------|------|--------------|
| **Featured 4★ summons** | Strong older roster picks | Roster depth, affinity dupes, team fillers |
| **Featured 4★ equipment** | Signature stat sticks / mechanics | Gear progression without 5★ |
| **3★ filler** | High-volume drops | **Stardust** → shop **Fates/Contracts**, mats, or universal dup tokens |

Design intent:

- **10-pull floor** guarantees periodic “something good” (4★+).
- **4★ pool** is curated — not generic trash.
- **3★** still feeds a **convertible economy** so sessions feel productive ([[Feature/CoreLog/Game-Design]] pillar: *meaningful progression every session*).

```mermaid
pie title Typical pull outcome mix (base rates, no pity)
    "3★ filler (Stardust)" : 94.3
    "4★ featured" : 5.1
    "5★ any" : 0.6
```

---

## 5) Payout math — how much to guarantee the target

### 5.1 Worst-case guarantee (two 5★ windows)

| Step | Pulls | Result |
|------|-------|--------|
| 1 | Up to **90** | First **5★** — **lose** 50/50 → other featured 5★ + **Chart Point = 1** |
| 2 | Up to **90** more | Second **5★** — **100% target** (Chart Point consumed) |
| **Total** | **≤ 180** | Hard cap to guarantee target **within one banner** |

Community rule of thumb (Genshin): save **~180 Premium Contracts** before committing if you need a **full guarantee** before banner expiry.

### 5.2 Best / average cases

| Scenario | Pulls to target | Chart Points used |
|----------|-----------------|-------------------|
| Lucky early 5★ + win 50/50 | 1–90 (often ~70–80 with soft pity) | 0 |
| First 5★ lose, second wins | ~2× first-5★ distance | 1 |
| Hit 5★ twice, both lose* | N/A — impossible with max 1 Chart Point | — |

\*With max **1** Chart Point, you cannot lose twice in a row on 5★ without winning the target on the second 5★.

### 5.3 Expected spend band (player-facing)

```mermaid
gantt
    title Pulls to target 5★ (conceptual bands)
    dateFormat X
    axisFormat %s

    section Lucky
    Win first 50/50     :0, 75

    section Typical
    Lose then guarantee :75, 150

    section Safe commit
    Full worst-case     :0, 180
```

| Player goal | Recommended saves | Risk if banner ends early |
|-------------|-------------------|---------------------------|
| “Try my luck” | 75–90 | May get off-banner featured 5★ + **lost Chart Point** |
| “I want this target” | **180** | Target guaranteed if pool unchanged |
| “Dabbler” | 10–30 | Sub-rewards only; pity carries forward |

### 5.4 Soft pity note (implementation)

Official FAQ states **90** hard pity. Live Genshin banners typically ramp 5★ rate after ~**74** pulls. For v1 spec:

- **Ship:** hard 90 + transparent counter in UI.
- **Tune later:** optional soft curve (74–89) if analytics show excessive tail pain.

---

## 6) Banner pool cadence (content rules)

Genshin pool inclusion (paraphrased official rules):

- Large mix of **rerun 5★ summons and 5★ weapons** in one banner.
- **Event-exclusive 5★** enters Chronicled only after **≥3** prior featured runs and **not** in recent limited banners.
- Pool **changes each rotation** — announce before pull.

**Greatest Summoner adaptation:**

| Pool slot | Content |
|-----------|---------|
| 5★ summons | 6–12 rerun signatures, at least one per element/role bucket |
| 5★ equipment | Staff/Hat/Cloak signatures tied to those summons |
| 4★ sub-reward | 6–8 strong summons + 4–6 gear pieces |
| 3★ filler | Generic gear + Stardust bundles |

Rotate on **season cadence** ([[Feature/CoreLog/Game-Design]] §12) — not every patch.

---

## 7) Fairness hooks (our game, not pure copy)

Align with existing acquisition philosophy:

| Hook | Implementation |
|------|----------------|
| **No dead end** | Chronicled is **accelerator**, not sole gate — [[Feature/CoreLog/Game-Design]] shard craft + contracts remain |
| **Duplicate value** | Off-target 5★ → affinity / universal tokens ([[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]] §3.2) |
| **Transparency** | Show pity, Chart Point, path, rates, expiry timer |
| **Chart Point expiry warning** | UI alert when `<14 days` left and Chart Point = 1 |
| **Ascension** | Never require duplicate pulls ([[Feature/CoreLog/Upgrade-System]]) |

---

## 8) UI / data checklist (implementation later)

- [ ] Pre-pull **Charted Path** modal (summon vs equipment → pick target)
- [ ] Banner hub: pool grid, sub-reward list, expiry, currency
- [ ] Pull history with 5★ / 50/50 / Chart Point annotations
- [ ] Pity counter (this banner type only)
- [ ] Chart Point indicator (0/1) + expiry callout
- [ ] Server-authoritative roll + audit log
- [ ] Telemetry: `banner_id`, `path`, `target_id`, `pity`, `chart_point`, `rarity`, `item_id`, `was_target`, `was_5050_win`

---

## 9) Comparison to other banner types (future)

| | **Limited featured** | **Chronicled** | **Standard / evergreen** |
|--|---------------------|----------------|--------------------------|
| Pool size | 1–2 featured 5★ | Many 5★ summons + gear | Broad permanent pool |
| Pre-select target | No | **Yes** | No |
| 50/50 loss | Often → standard | → **other featured 5★** | N/A |
| Guarantee stack | Limited pity + fate | **1 Chart Point** | Separate pity |
| Pity carry | Per banner type | **Across Chronicled only** | Own track |
| Best for | New releases | **Missing reruns** | Filler / new players |

---

## 10) Idea refiner (Sections 1–8)

**Feature:** Chronicled Banner — chart target summon or equipment, mega-pool rerun gacha with 1-point guarantee and curated sub-rewards.

### Refiner result (Section 1–8)

- **Purpose clarity:** **Strong.** Supports “collect the greatest roster” fantasy and **rerun accessibility** without diluting limited-banner hype. Removes “wrong category” pain (summon vs gear) via Charted Path.
- **Value depth:** **Medium–high.** One meaningful pre-commit decision (path + target); periodic 10-pull wins; 50/50 creates tension but **loss still gives featured 5★**, not trash. Less strategic depth than combat — appropriate for monetization layer.
- **Cost pressure:** **Medium–high.** Needs banner UI, path picker, separate pity track, Chart Point state, roll simulator QA, liveops pool config, expiry edge cases, and clear player education.
- **Failure risk:** **High if mis-communicated.** Chart Point expiry feels predatory if players don’t know the ~180 rule. Pool bloat confuses new Roblox players. Engineering bugs on carry-over pity vs reset Chart Point erode trust fast.
- **Alternatives status:** **Viable cheaper paths exist** — single featured rerun banner (existing gacha), shard shop “pick any rerun at 2× cost”, or battle-pass track piece. Chronicled is **not** minimum scope; it’s a **retention + spend** layer for engaged players.
- **Feasibility status:** **Feasible post-core summon loop.** No exotic VFX; hardest parts are **economy simulation**, **UI clarity**, and **liveops tooling**. Should not ship before basic limited banner + shard craft work.
- **Rollout readiness:** **Prototype-ready, live-not-ready.** Needs telemetry, pity QA matrix, and copy/legal rates display. Suggest mocktest harness + `/summon` dev menu before prod.
- **Success criteria readiness:** **Needs numeric targets.** Suggest: banner participation rate, conversion among players with ≥90 saved contracts, refund/chargeback rate, support tickets mentioning “lost guarantee”, retention week-over-week during Chronicled window.

### Quick scorecard (1–5)

| Dimension | Score | Note |
|-----------|-------|------|
| Identity fit | **4** | Matches summoner collection + fair grind pillars |
| Strategic depth | **3** | Target choice matters; pulls themselves are low skill |
| Player clarity | **2** | Complex — must invest heavily in UX/education |
| Engineering cost (reverse) | **2** | Separate state machine + QA combos |
| Content cost (reverse) | **3** | Reuses reruns; pool curation still work each rotation |
| QA risk (reverse) | **2** | Pity carry + Chart Point reset matrix is error-prone |
| Scalability | **4** | Adds a liveops knob without new combat systems |

### Decision

- **Refine More / Ready for Tradeoff:** **Ready for Tradeoff** (after UX copy + v1 boundary)
- **Why:** Identity and revenue depth are solid; cost and clarity risks={need explicit v1 scope}. Run **`@idea-tradeoff`** next to decide: copy Chronicled 1:1 vs simplify Chart Point carry, reduce pool size, or tie to shard shop backstop.

---

## 11) Recommended v1 boundaries (preview for tradeoff)

| Must keep | Can defer |
|-----------|-----------|
| Charted Path (summon **or** equipment) | Soft pity curve |
| 90 hard pity + 10-pull 4★+ floor | Full 12-wide 5★ pool (start 6) |
| 50/50 + 1 Chart Point guarantee | Cross-banner pity sync UI |
| Pity carries across Chronicled rotations | Equipment path (summon-only v1 if needed) |
| Transparent counters + expiry warning | Historical pull browser |

---

## 12) Sources

- [HoYoLAB — "Chronicled Wish" Rules & FAQ](https://www.hoyolab.com/article/25616093) — official rules, pity carry, Chart Point reset
- [IGN — Chronicled Wish 4.5](https://www.ign.com/wikis/genshin-impact/Genshin_Impact_4.5_Chronicled_Wish_Details)
- [GameRant — Chronicled Banner guide](https://gamerant.com/genshin-impact-chronicled-wish-banner-guide-pity-carry-character-permanent/) — player-facing ~180 pull guidance
- [Genshin Wiki — Chronicled Wish rates](https://genshin-impact.fandom.com/wiki/Chronicled_Wish)
