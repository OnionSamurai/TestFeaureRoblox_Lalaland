---
title: "Game Design — Technical Architecture & UX"
date: 2026-05-21
doc_type: design
status: active
tags:
  - devlog/gamedesign
  - gamedesign/technical
related:
  - "[[GameDesign/README]]"
  - "[[Feature/CoreLog/Card-Summon-Battle-Core]]"
---

# 🖥️ Technical Architecture & UX Design

To maintain competitive integrity and deliver a premium user experience, the technical architecture separates exploration, battle UI, and client-server authority.

## 🎛️ Battle-Only UI Mounting

To preserve immersion and keep the Roblox workspace clean, combat UI elements do not exist on default join.

* **Exploration Mode:** When wandering around lobby or hub spaces, the card hand strip, energy bar, and combat HP readouts are unmounted. A small bottom-right **Bag** (Inventory) button is visible to allow inventory edits outside of battle.
* **Combat Mode:** Upon stepping into an active combat zone (`battleradius`) or starting a battle session:
  * The bottom-right inventory button is hidden.
  * The battle HUD (card hand, energy orb, target health plates) is mounted into `PlayerGui`.
* **State Resiliency:** The client UI responds directly to replicated state snapshots (e.g., reconnecting midway through a battle will reconstruct the exact hand and energy states from the server).

## 🛡️ Client-Server Authority

The game uses a strict server-authoritative model to prevent exploits and cheats.

| Core System | Server Responsibility | Client Responsibility |
| :--- | :--- | :--- |
| **Card Generation** | Rolls random cards from the snapshot pool using a battle-seeded draw index. | Receives replication state and renders draw/float animations. |
| **Energy & Cooldowns** | Authoritatively counts regen ticks and validates resource availability. | Interpolates cooldown wheels and displays active resource levels. |
| **Action Execution** | Validates card target validity, spends energy, and applies damage/healing. | Fires action triggers and renders visual effects (VFX) and projectile lines. |

## 💎 Fair Monetization Guardrails

Monetization is designed to respect the player's time and effort:
* **No Hard Power Locks:** Core progression materials are entirely earnable through in-game boss loops.
* **Accelerators over Blockers:** Purchases focus on progression acceleration (e.g., shard/pull boosts) and personal expression (summon skins, visual themes, special titles).
* **Guarantees:** All summon rolls feature transparent rates and pity systems to prevent excessive bad-luck frustration.
