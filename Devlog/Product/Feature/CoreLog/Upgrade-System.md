---
title: "CoreLog — Upgrade System"
date: 2026-05-21
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/progression
  - game/upgrade
packages: []
related:
  - "[[Feature/CoreLog/Game-Design]]"
  - "[[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]]"
  - "[[Feature/CoreLog/Card-Summon-Battle-Core]]"
  - "[[Sketch/Game Design Canvas]]"
---

# Upgrade System

**Purpose:** One player-facing place to spend materials and grow power — without scattering upgrades across ten menus. Aligns with product pillars in [[Feature/CoreLog/Game-Design]].

**Player summary:** **Fight → Loot → open Summoner Forge → Upgrade → Unlock → Repeat**.

---

## 1) One hub — Summoner Forge

All permanent upgrades live in a single hub (world interactable + menu):

| Tab | Lane | What the player upgrades |
|-----|------|---------------------------|
| **Summons** | Summon growth | Level, Ascension, Awakening (per summon) |
| **Gear** | Equipment | Staff / Hat / Cloak — tier, level, rank |
| **Deck** | Deck growth | Deck size, key card upgrades, card focus |
| **Hunt** | AFK support | Hunting Ground slots, duration cap, zone efficiency |

> [!tip] UX rule
> If it costs mats and changes save-backed power, it should be reachable from **Summoner Forge** (or a sub-panel opened only from there). Avoid hidden upgrade buttons on random NPCs.

**Unlock cadence:** Forge tab unlocks follow account progression (tutorial → summons → gear → deck → hunt), not all tabs day one.

---

## 2) Four parallel upgrade lanes (+ Hunt tab)

Matches macro loop §4 in [[Feature/CoreLog/Game-Design]]. If one lane stalls, another still moves.

```mermaid
flowchart TB
  subgraph forge [Summoner Forge]
    S[Summons tab]
    G[Gear tab]
    D[Deck tab]
    H[Hunt tab]
  end
  F[Fight and loot] --> forge
  forge --> F
```

### Lane A — Summon growth (per summon id)

| Track | Input | Player feel | Guardrail |
|-------|--------|-------------|-----------|
| **Level** | Gold + Common Essence | Frequent small wins | Cheap; cap raised by Ascension |
| **Ascension** A0→A6 | Elite mats + Boss Cores + gold | “I can always progress by playing” | **Never** requires duplicate pulls |
| **Awakening** W0→W6 | Duplicates or universal tokens | Identity / efficiency boost | Optional; not a wall for normal PvE |

See [[Feature/CoreLog/Game-Design#4.1) Summon Ascension vs Duplicate Awakening (required split)]].

**v1 ship:** Level + Ascension only. Awakening after core loop is stable.

---

### Lane B — Gear growth (staff first in v1)

| Track | Input | Player feel |
|-------|--------|-------------|
| **Tier** | Dust + sigils + boss cores | Rarity jump (Common→Mythic) |
| **Level** | Dust + gold | Baseline stat scaling |
| **Rank** | Sigils + cores | Breakpoint perk unlock |
| **Mastery** | Combat use count | Skill feels better (25/50/100…) |

**Role identity (unchanged):** Staff = solver; Hat = control; Cloak = mitigation. See [[Feature/CoreLog/Game-Design#7) Equipment Progression (Staff/Hat/Cloak)]].

**v1 ship:** **Staff** tier + level + rank only. Hat/Cloak tabs hidden or “coming soon.”

---

### Lane C — Deck growth

| Track | Input | Player feel |
|-------|--------|-------------|
| **Deck size** | Account milestones + gold | 12 → 14 → 16 → 18 → 20 cards |
| **Card upgrade** | Essence + sigils (per card id) | Cost / CD / potency on key cards |
| **Signature weight** (later) | Per-summon mats | “I see *my* summon’s cards more often” |

Combat depth stays **Strike / Guard / Tactic** + stacks — not twelve skill trees. See [[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]].

**v1 ship:** Deck size milestones + upgrades on **3–5 core cards** per starter summon.

---

### Lane D — Hunt (AFK, not combat power)

Upgrades here affect **Hunting Ground** only — not battle DPS.

| Upgrade | Effect |
|---------|--------|
| **Slot unlock** | 1 → 2 → 3 parallel hunt timers |
| **Duration cap** | Max stored time per assignment (e.g. 4h → 8h → 12h) |
| **Zone efficiency** | Small +% yield when element matches zone |

Assign **bench summon** + **cleared zone** + **time** → claim normal loot. See [[Feature/CoreLog/Game-Design#10.5) Hunting Ground (AFK)]].

**v1 ship:** Slot 1→2 + duration cap only.

---

## 3) Shared currency ladder (one economy)

All lanes pull from the same material tiers (§6 in Game Design):

| Tier | Materials | Typical sources | Used for |
|------|-----------|-----------------|----------|
| **Common** | Essence, gold | Normals, AFK hunt, quick fights | Level, small card upgrades |
| **Elite** | Arc Sigils, evolution mats | Elites, zones | Ascension steps, gear rank |
| **Boss** | Boss Cores | World bosses | Ascension gates, gear tier breaks |
| **Weekly** | Mythic Catalysts | Weekly bosses | Late ascension / high mastery nodes |
| **Duplicate** | Copies / universal tokens | Pulls, events, conversion | Awakening only |

### Reward split (active vs AFK)

| Source | Can fund |
|--------|----------|
| **Active play** | All tiers + mastery + contracts |
| **Hunting Ground** | Common + slow shards only |

---

## 4) Upgrade cadence (what players feel)

| Rhythm | Target | Examples |
|--------|--------|----------|
| **Quick** (2–5 min) | Always a button to press | Summon level, small card tick |
| **Session** (20–40 min) | One meaningful step | Ascension stage, gear rank, deck size milestone |
| **Long** (days) | Chase goal | Awakening node, hunt slot 3, mythic tier |

Design check: after every session, Forge shows **at least one** affordable upgrade or a clear “farm X more” goal.

---

## 5) Forge UI — “easy to upgrade”

### Layout (per tab)

1. **Top:** owned currency bar (essence, gold, sigils, cores — only what this tab uses).
2. **Left:** pick target (summon portrait / gear piece / deck preset / hunt slot).
3. **Center:** upgrade tree or next-node card (cost, before/after, one primary action).
4. **Right:** “Next recommended” from catalog (see §6).

### One-action rule

- Primary button: **Upgrade** (or **Unlock** for milestones).
- Show **missing mats** with “where to get” link (zone / elite / boss), not dead ends.
- Batch where safe: “Upgrade to level 15” if player has mats (QoL, optional v2).

### Recommended upgrade chip

Server or client reads player state + catalog → highlights **one** suggestion per login:

- Example: “Ascension A2 ready for Starter Fox” or “Deck 14/20 unlock available.”

Reduces “I have mats but don’t know what to buy.”

---

## 6) Data-driven catalog (implementation target)

Balance and costs live in **one config surface**, not scattered magic numbers.

| Module (planned) | Role |
|------------------|------|
| `src/shared/config/UpgradeCatalog.luau` | All nodes: lane, id, prereqs, costs, rewards |
| `src/shared/config/UpgradeCosts.luau` | Scaling tables / formulas |
| `src/shared/Battle/UpgradeTypes.luau` | Typed lane + node ids |
| Server upgrade service | Validate cost, apply save, fire events |
| Client Forge UI | Render from catalog + player snapshot |

### Example catalog entry (shape)

```lua
-- illustrative only
{
  id = "summon_fox_ascension_a2",
  lane = "SummonGrowth",
  targetKind = "Summon",
  targetId = "summon_starter_fox",
  track = "Ascension",
  fromStage = 1,
  toStage = 2,
  costs = {
    { itemId = "essence_common", amount = 500 },
    { itemId = "sigil_elite", amount = 12 },
    { itemId = "gold", amount = 2000 },
  },
  effects = { levelCap = 30 },
  prereqNodeIds = { "account_zone1_clear" },
}
```

New upgrades = new rows, not new UI screens.

---

## 7) v1 scope checklist

| Lane | Ship in v1 | Defer |
|------|------------|-------|
| Summon | Level + Ascension A0–A3 (starter) | Awakening tree |
| Gear | Staff tier/level/rank | Hat, cloak, mastery capstones |
| Deck | Size 12→16 + 3 card upgrades | Signature weight tuning |
| Hunt | 2 slots + 8h cap | Efficiency passives, slot 4+ |

---

## 8) Open decisions

- [ ] Forge world placement: hub only vs also open from battle camp
- [ ] Whether **Hunt** tab upgrades cost mats or only account milestones
- [ ] Global “+5% all damage” account buffs — **avoid** unless capped (see Progression Loop doc)

---

## 9) Related docs

- [[Feature/CoreLog/Game-Design]] — pillars, rewards, ascension/awakening split, hunting ground
- [[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]] — permanent vs temporary power, generator/signature tracks
- [[Sketch/Game Design Canvas]] — product comparison and AFK note
