---
title: "Game Design — Core Combat System"
date: 2026-05-21
doc_type: design
status: active
tags:
  - devlog/gamedesign
  - gamedesign/combat
related:
  - "[[GameDesign/README]]"
  - "[[Feature/CoreLog/Card-Summon-Battle-Core]]"
  - "[[Feature/CoreLog/Summon-Roster-Switching-Rules]]"
---

# ⚔️ Core Combat System (The Battle Loop)

Combat in **Greatest Summoner** is a real-time, card-driven, pet-centric battlefield where players command and support their active summon.

## 👥 Summon Roster & Active State

* **One Active Summon:** While players can carry multiple summons on a run, only **one active summon** stands on the battlefield at a time. The rest remain on the **Bench**.
* **Switching Rules:** Switching consumes **high** resource cost, triggers cooldown, and swaps to that summon’s **deck line** (draw/discard progress preserved). Bench summons are not normal direct targets.
* **Targeting Priority:** By default, enemies focus their attacks on the active summon. The player (Summoner) is only targeted directly under explicit boss rules or mechanic exceptions.

## 🃏 Summon Deck & Cooldown Draw

Each summon owns a constructed **deck** (minimum **20** cards, maximum **3** copies of the same card). Decks are edited **outside battle**.

In combat, the **Active summon** drives a single **cooldown wheel**:

* **Shuffle once** when the summon’s deck enters play (battle start or first activation).
* **Draw on wheel tick** from the **draw pile** into hand (sequential rotation — **not** weighted random pulls).
* When the **draw pile** is empty, **shuffle the discard pile** into a new draw pile and continue.
* **No reroll-all-hand** on tick — depth comes from deck order, switch, and stack play.

Authoritative detail: [Card-Summon-Battle-Core.md](../Feature/CoreLog/Card-Summon-Battle-Core.md).

## ⚡ Hand & Energy Management

* **Hand Cap (`handMax`):** Per-summon attribute — typically **1** (singles) or **2** (pairs). Defines max held cards and usual draw batch per wheel tick.
* **Generation Overflow (No Queue):** If the wheel completes while hand is full, it enters **Ready** until a slot opens; no queued cards.
* **Combat Energy:** Playing cards spends **player combat energy**, which **regenerates during the fight** (default: +1 every 2 seconds, max 10).
* **Exploration Energy:** Separate out-of-battle resource — not used for card play in combat.

## 🎯 Target Registry & Faction Resolution

* **Opaque Target IDs:** Every targetable entity in a battle is assigned a stable, server-authoritative ID (`MonsterId` / `BattleTargetId`) to prevent client-side exploit spoofing.
* **Target Selection UX:** The client features target highlights, click-to-pick nameplates, and tab-cycling to easily lock targets in busy scenes.
* **Ally Support:** Healing spells target either the Summoner, their active summon, or teammates' summons when grouped in a party.
