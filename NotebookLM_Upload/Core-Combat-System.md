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

* **One Active Summon:** While players can carry multiple summons on a run, only **one active summon** stands on the battlefield at a time. The rest remain in the **Bench** state.
* **Switching Rules:** Switching between summons is highly regulated. It consumes resources, triggers a cooldown, and bench summons are protected from normal enemy targeting.
* **Targeting Priority:** By default, enemies focus their attacks on the active summon. The player (Summoner) is only targeted directly under explicit boss rules or mechanic exceptions.

## 🃏 Cooldown-Based Card Generation

Instead of drawing cards from a shuffled 60-card deck, Greatest Summoner uses dynamic battle-time **Generators** that spawn cards directly into the player's Hand:

* **Two Generators:** Battle-time card generation is split between two sources:
  1. The **Player Character** generator.
  2. The **Active Summon** generator.
* **Cooldown Wheels:** Each generator cycles independently (visualized as a wheel on the UI). Upon cycle completion, it draws a card from its configured pool based on weighted rarity definitions.

## ⚡ Hand & Energy Management

* **Hand Cap:** The hand is strictly capped (starting at **4 cards** and scalable to **20 cards**).
* **Generation Overflow (No Queue):** If a generator completes a cycle while the hand is at capacity, it halts and holds in a "Ready" state (the UI wheel stays full). No extra cards are queued or banked. Once a slot opens up, the delivery is resolved and the cycle restarts.
* **Energy Economy:** Playing cards requires energy. Energy regenerates automatically over time (default: +1 energy every 2 seconds, starting with 3/10 energy on encounter start).

## 🎯 Target Registry & Faction Resolution

* **Opaque Target IDs:** Every targetable entity in a battle is assigned a stable, server-authoritative ID (`MonsterId` / `BattleTargetId`) to prevent client-side exploit spoofing.
* **Target Selection UX:** The client features target highlights, click-to-pick nameplates, and tab-cycling to easily lock targets in busy scenes.
* **Ally Support:** Healing spells target either the Summoner, their active summon, or teammates' summons when grouped in a party.
