---
title: "Game Design — Greatest Summoner (Roblox-first)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
  - game/afk
packages: []
related:
  - "[[Feature/CoreLog/Upgrade-System]]"
  - "[[Sketch/Game Design Canvas]]"
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!note]- This note
> **Why:** Design prose — see map for shipped deps.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Game Design — Greatest Summoner (Roblox-first)

Purpose: one clear product blueprint to keep gameplay simple for Roblox players, prevent boredom, maintain refreshing challenge, and support strong long-term monetization without pay-to-win frustration.

---

## 1) Product Pillars

1. **Easy to understand in 5 minutes**
   - Players instantly understand: summon, use cards, defeat monsters, get stronger.
2. **Meaningful progression every session**
   - Every run gives visible progress (mats, shards, mastery, currency), even with bad RNG.
3. **Refreshing challenge, not stat walls**
   - New mechanics and patterns over pure HP inflation.
4. **Build expression**
   - Summon choice + staff identity + deck choices create different playstyles.
5. **Fair monetization**
   - Spending accelerates progress, but core power remains grindable and skill-relevant.

---

## 2) Core Fantasy and Combat Identity

**Fantasy:** become the "Greatest Summoner" by commanding and growing summons, not by replacing them with player-only DPS.

**Combat identity:**
- Enemies target summons first by default.
- Player is directly targeted only by explicit boss/skill rules.
- Staff role is the "solver": heal, shield, buff, debuff, dispel, cleanse, curse, and burst setup.

**v1 summon roster rule:**
- Per run, players may carry multiple summons, but only one is **Active** in battle.
- Non-active summons are Bench state.
- Switching uses cost + cooldown and follows deterministic target/card rules in [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

This keeps battles readable, tactical, and true to the summoner theme.

---

## 3) Simple Core Loop (Minute-to-minute)

1. Explore and engage encounter.
2. Use deck cards to protect/empower summons and break enemy mechanics.
3. Win battle and claim rewards.
4. Spend rewards on summon growth, equipment growth, and deck refinement.
5. Challenge higher tier content for rare progression keys.

Player-facing summary: **Fight -> Loot -> Upgrade -> Unlock -> Repeat**.

---

## 4) Progression Architecture (Macro Loop)

Use 4 parallel tracks so players always have "next goal":

1. **Summon Collection**
   - Unlock summons via shards/pacts/contracts.
2. **Summon Growth**
   - Level, breakthrough, evolve, and mastery.
3. **Equipment Growth**
   - Tier, level, rank, and skill mastery.
4. **Deck Growth**
   - Deck size progression 12 -> 20 and stronger card synergies.

If one track stalls, players can progress another and still feel momentum.

**Implementation detail:** all spend flows and Forge UX are specified in [[Feature/CoreLog/Upgrade-System]] (**Summoner Forge**, shared catalog, v1 scope).

---

## 4.1) Summon Ascension vs Duplicate Awakening (required split)

To match the proven model while keeping fairness, use two separate systems:

### A) Ascension (material-based, gameplay core)

- Purpose: raise summon level cap and core stat growth.
- Input: boss materials, elite materials, common mats, gold.
- Access: fully earnable by active gameplay.
- Player expectation: "I can always progress by playing."

### B) Awakening (duplicate-based, optional high-end boost)

- Purpose: unlock summon-specific trait upgrades (constellation-style nodes).
- Input: duplicate summon copies or universal awakening tokens.
- Access: from pulls/events/shard conversion.
- Player expectation: "This enhances my summon identity, but does not block base progression."

### Guardrail policy (anti pay-to-win frustration)

- Ascension never requires duplicate pulls.
- Core PvE progression and level caps are reachable via gameplay only.
- Awakening should improve efficiency/style, not become a hard wall for normal content.
- Add duplicate conversion to universal tokens to reduce bad-luck frustration.

### Suggested caps

- Ascension stages: A0 -> A6
- Awakening nodes: W0 -> W6

This mirrors familiar gacha structure while preserving trust and long-term retention on Roblox.

---

## 5) How Players Get New Summons

### Acquisition Paths

1. **Shard Craft Path (reliable)**
   - Collect summon-specific shards from content and craft unlock.
2. **Contract Path (challenge-gated)**
   - Clear specific elite/boss conditions to sign summon contracts.
3. **Event Path (live content)**
   - Seasonal summons with reruns and pity conversions.
4. **Evolution Path (long-term)**
   - Existing summons can evolve to advanced forms.

### Why this works

- RNG excitement exists, but no dead ends.
- Players always move toward unlock via guaranteed shard accumulation.

---

## 6) Reward and Drop Economy (Challenge-Reward System)

### Content Tier -> Reward Tier

- **Normal mobs** -> Common Essence, low shard drops
- **Elites** -> Elite Sigils, evolution materials
- **World Bosses** -> Boss Cores (breakthrough keys)
- **Weekly Bosses** -> Mythic Catalysts (high-end mastery/evolution gates)
- **Endgame modes** -> Seasonal emblems, cosmetics, prestige titles

### Design rule

Harder content should grant progression keys, not just larger numbers of the same loot.

---

## 7) Equipment Progression (Staff/Hat/Cloak)

### Role Identity

- **Staff:** support solver (heal/shield/buff/debuff/dispel/curse)
- **Hat:** control and status utility
- **Cloak:** survivability and mitigation

### Four-layer upgrade model

1. **Tier:** Common -> Rare -> Epic -> Mythic
2. **Level:** baseline stat scaling
3. **Rank:** breakpoint mechanics unlock
4. **Mastery:** usage-based proficiency improvements

### Upgrade currencies

- Common Dust (frequent)
- Arc Sigils (elite)
- Boss Cores (tier breakthroughs)
- Mythic Catalysts (late-node unlocks)
- Gold (global sink)

---

## 8) Skill Mastery System (Usage matters)

Skill mastery should reward reliability and identity, not only raw damage.

### Suggested milestones

- **25 uses:** small potency bump
- **50 uses:** quality-of-life bump
- **100 uses:** choose 1 major perk (cost, cooldown, potency, or utility)
- **250 uses:** enhance chosen perk
- **500 uses:** cosmetic/prestige + minor capstone

### Example 100-use perk choices (staff skill)

- Cost reduction (with floor)
- Potency increase
- Utility add-on (small shield, cleanse tick, or debuff extension)

Mastery should change how the skill feels to use, not just increase one number.

---

## 9) Deck and Encounter Balance Blueprint

### Deck progression

- Each **summon** maintains its own deck (**minimum 20** cards, **maximum 3×** duplicate per card id).
- Decks are edited **outside battle**; in-fight draws come from shuffled **draw pile** rotation (see [Card-Summon-Battle-Core.md](../Feature/CoreLog/Card-Summon-Battle-Core.md)).
- Summon **`handMax`** (typically **1** or **2**) sets hand size and draw batch — not a global 4–20 player hand.
- Keep pacing tight: cap-1 summons use faster wheels and careful default deck costing.

### Encounter response model

Each notable enemy should require 2-3 answers:
1. one survival answer (heal/shield),
2. one control answer (dispel/cleanse/debuff),
3. one damage or burst-window answer.

This keeps fights strategic and prevents one-button metas.

### Summon switching response constraints (v1)

- Cards tied to benched summons become dormant by default (no implicit full-power play from bench).
- Enemy attacks are cast-lock then redirect if target becomes invalid; attacks are not null by default.
- Bench summons are not normal enemy targets.

These rules are locked in [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md) and should be treated as override over older ambiguous assumptions.

### Baseline pacing targets

- Common fight: 20-40s
- Elite fight: 45-90s
- Boss fight: 90-150s

Tune mechanics first, HP second.

---

## 10) Anti-Boredom System (Refresh without confusion)

1. **Mechanic rotation**
   - Weekly affixes, boss behavior variants, and encounter mutators.
2. **Goal rotation**
   - Alternate goals: unlock summon, push mastery, farm breakthrough, climb rank.
3. **Build rotation**
   - Encourage different staff/summon/deck archetypes with targeted rewards.
4. **Seasonal identity**
   - Theme-driven events with clear, limited-time chase rewards.

Do not overload new players; unlock complexity gradually by account progression.

---

## 10.5) Hunting Ground (AFK)

> [!note] Simple v1 scope
> **Hunting Ground only** — no separate Training Ground, no stand-and-roll loop. AFK = assign a summon to farm a **cleared zone**, claim later.

**Purpose:** Players who love the game but have little time still earn **normal progression mats** between active sessions. Active play stays required for bosses, mastery, and breakthrough keys (see §6).

### Player flow

1. Unlock **Hunting Ground** (hub / camp UI) after early progression.
2. **Assign** an owned summon (usually from **bench**, not the Active battle slot) + a **cleared zone** + a **duration** (e.g. 2h / 4h / 8h).
3. **Claim** on return — burst “while you were away” loot from that zone’s **normal** drop table.

### Expedition slots

- Each slot = one parallel hunt timer (not extra monsters in combat).
- Start with **1 slot**; unlock more via account progression (zone clears, quests).
- Cap total stored time per slot (e.g. 8–12h) so AFK does not replace daily play.

### What makes a summon good at hunting

| Factor | v1 rule |
|--------|---------|
| **Element ↔ zone** | Matching element (when zones have one) → small yield bonus (+15–25%). |
| **Combat power** | Does **not** affect hunt yield (DPS, cards, generator speed). |
| **Future** | Optional `hunt` tag or region-native summon — not required for first ship. |

### Rewards — in vs out

| AFK hunting **can** drop | AFK hunting **cannot** drop |
|--------------------------|-----------------------------|
| Common Essence, gold, low shards (§6 normal mob tier) | Boss Cores, breakthrough keys, weekly catalysts |
| Slow progress on material tracks | Combat skill mastery (25/50/100 uses) |
| | Elite/world-boss-tier tables |

### Design guardrails (vs Slime RNG reference)

- **Borrow:** claim-on-return pacing, always something to collect.
- **Reject:** AFK roll as the whole game; influencer bait as the hook.
- **Combat unchanged:** still **one Active** summon in battle; hunting uses roster assignment, not extra field slots.

**Sketch:** [[Sketch/Game Design Canvas]] (crossover + current product groups).

---

## 11) Monetization Strategy (Dominance with trust)

### Monetize convenience and expression, not hard power locks

- Summon/gear pull acceleration
- Battle pass progression acceleration
- Cosmetics (summon skins, VFX themes, UI themes, titles)
- Account convenience (loadout slots, QoL tools)

### Guardrails

- All core progression materials must be earnable via gameplay.
- Paid users progress faster, not into exclusive mandatory power.
- Keep pity/guarantee systems visible and understandable.

Long-term dominance comes from retention trust, not short-term squeeze.

---

## 12) Year-1 Content Ladder (high-level)

1. **Launch window**
   - 2-3 zones, 8-12 summons, 2 world bosses, 1 weekly boss loop.
2. **Quarter updates**
   - New zone mechanics, 2-3 summons, mastery extensions, new challenge mode.
3. **Season cadence**
   - Event summon reruns, seasonal affixes, leaderboard resets, cosmetic theme bundles.

Live cadence should regularly add "new problems to solve," not only stronger stats.

---

## 13) Success Metrics (product health)

Track these from early live:

- D1/D7/D30 retention
- Session count per player/day
- Avg run completion and fail reasons
- Progress velocity per track (summon/equip/deck/mastery)
- Build diversity (top loadout concentration)
- Conversion rate and payer retention

If build diversity collapses, rebalance mechanics before adding new content volume.

---

## 14) Immediate Implementation Priorities

1. Lock summon-first targeting rules and exceptions.
2. Finalize material tier mapping by content tier.
3. Add mastery milestone framework (25/50/100/250/500).
4. Ship first complete equipment progression path (staff first).
5. Tune challenge blueprint against target fight-time ranges.

This sequence creates a stable foundation for both retention and monetization scaling.

