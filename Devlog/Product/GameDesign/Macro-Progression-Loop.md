---
title: "Game Design — Macro Progression Loop"
date: 2026-05-21
doc_type: design
status: active
tags:
  - devlog/gamedesign
  - gamedesign/progression
related:
  - "[[GameDesign/README]]"
  - "[[Feature/CoreLog/Upgrade-System]]"
  - "[[Feature/CoreLog/Progression-Loop-And-Battle-Stacks]]"
---

# 📈 Macro Progression & Loop

The meta progression loop keeps players engaged through four parallel growth paths. If players hit a wall in one track, they can invest resources into another to sustain progression momentum.

```mermaid
graph TD
    Fight[Fight & Loot] --> Upgrade[Summoner Forge]
    Upgrade --> Summons[Summon Growth]
    Upgrade --> Gear[Gear Growth]
    Upgrade --> Deck[Deck Growth]
    Summons & Gear & Deck --> Push[Challenge Harder Content]
    Push --> Fight
```

## 🐾 1. Summon Collection & Unlock
Players acquire and discover new summons through:
* **Shard Crafting:** Collecting summon-specific shards from encounters to synthetically craft the summon.
* **Contracts:** Defeating high-level elites or completing special requirements to sign permanent contracts.
* **Events:** Live content updates featuring seasonal summoning pools with pity safety-nets.

## ⭐ 2. Summon Growth (Ascension vs. Awakening)
To keep the game fair for free-to-play players while retaining monetization incentives, summon growth is split into two systems:

### A) Ascension (Material-Based)
* **Goal:** Raises level caps and core stat scaling.
* **Cost:** Boss materials, common essences, and gold.
* **Access:** Fully earnable via gameplay (defeating world/weekly bosses).

### B) Awakening (Duplicate-Based)
* **Goal:** Unlocks passive traits and custom node buffs.
* **Cost:** Duplicate summon pulls or universal awakening tokens.
* **Access:** Earned through summon pulls, special events, or token conversion.
* **Guardrail:** Ascension never requires duplicates, ensuring the core PvE campaign is beatable without spending.

## 🛡️ 3. Equipment Growth (The Summoner's Gear)
The player scales their support abilities via three distinct gear pieces:
* **Staff:** Support spells (heals, shields, cleanses, buffs).
* **Hat:** Status effect controls and utility.
* **Cloak:** Mitigation and player survivability.

### Upgrade Lanes:
1. **Tier:** Common → Rare → Epic → Mythic.
2. **Level:** Standard stat scale-ups.
3. **Rank:** Unlocks major breakpoint mechanics.
4. **Mastery:** Usage-based proficiency upgrades.

## 🃏 4. Deck Growth
* Players start with small deck limits (**12 cards**).
* Account progression unlocks slot capacity increases up to **20 cards**, enabling deeper build synergies and custom deck layouts.
