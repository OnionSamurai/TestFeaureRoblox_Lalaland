---
title: "Game Design — Game Modes & AFK Hunting"
date: 2026-05-21
doc_type: design
status: active
tags:
  - devlog/gamedesign
  - gamedesign/modes
related:
  - "[[GameDesign/README]]"
  - "[[Feature/CoreLog/Game-Design]]"
---

# 🗺️ Game Modes & AFK Hunting

Greatest Summoner balances active challenge-reward loops with a supportive idle mechanics to fit various player schedules.

## ⚔️ Active Combat Encounters

Fights are tuned by mechanical difficulty rather than artificial HP bloating. 

| Encounter Type | Target Fight Time | Key Rewards |
| :--- | :--- | :--- |
| **Normal Mobs** | 20–40 seconds | Common Essence, low shards, gold |
| **Elites** | 45–90 seconds | Elite Sigils, base evolution materials |
| **World Bosses** | 90–150 seconds | Boss Cores (Ascension breakthroughs) |
| **Weekly Bosses** | 90–150 seconds | Mythic Catalysts (High-end mastery unlocks) |

---

## 🏕️ Hunting Ground (AFK Loop)

The **Hunting Ground** is an idle system designed to reward players for their offline time without overshadowing active play.

### Player Flow:
1. **Assign:** Send an owned **benched (inactive)** summon to a previously **cleared zone**.
2. **Set Duration:** Select a time slot (e.g., 2h, 4h, or 8h).
3. **Claim:** Return to the camp UI and collect accumulated loot based on that zone's normal drop table.

### Key Rules & Mechanics:
* **Elemental Matching:** Assigning a summon whose element matches the zone's element grants a **+15% to 25% yield bonus**.
* **Combat Power Ignored:** Combat stats, card lists, and speed do not affect AFK farming rates. Yield is determined solely by element match and level brackets.
* **Farming Slots:** Starts with **1 slot**, with additional slots unlockable through progression. The maximum stored time is capped (e.g., 8–12 hours) to encourage active log-in cycles.

### Reward Guardrails:
* **Allowed Drops:** Common essences, gold, and low-tier shards (matching normal mob loot).
* **Restricted Drops:** AFK hunting **cannot** drop World Boss Cores, weekly catalysts, breakthrough keys, or progress combat skill mastery. Active gameplay remains the only avenue for high-tier evolution keys.
