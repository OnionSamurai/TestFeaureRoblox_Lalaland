---
title: "Game Design — Core Docs"
date: 2026-05-21
doc_type: design
status: active
tags:
  - devlog/gamedesign
  - devlog/core-doc
related:
  - "[[Feature/CoreLog/Game-Design]]"
  - "[[Feature/README]]"
---

# Game Design (Core Docs)

Welcome to the central repository for core game design documentation of **Greatest Summoner**. 

This folder contains high-level vision, rules, balance guidelines, and architectural design files outlining the systems and mechanics that govern the game.

## 🧭 Navigation

- **[[Core-Combat-System]]:** Active vs. benched summons, dynamic card generators, and hand/energy mechanics.
- **[[Macro-Progression-Loop]]:** Summon unlocks, Ascension vs. Awakening growth paths, equipment upgrades, and deck scale-ups.
- **[[Game-Modes]]:** Active combat tiers (mobs, elites, bosses) and element-based AFK Hunting Grounds.
- **[[Technical-UX-Design]]:** Battle-only UI mounting, client-server authority patterns, and monetization guardrails.

## 📁 Related Docs
- Main Feature Design Logs: `[[Feature/README]]`
- Game Design Specification: `[[Feature/CoreLog/Game-Design]]`

## 🎣 Hook Design Pillar (Core)

The primary hook for **Greatest Summoner** is:
> "Collect, command, and showcase summons that feel personally owned."

This hook should be validated in every major system using four checks:

1. **Fantasy Promise:** Does the feature reinforce "summoner commander" identity?
2. **Ownership:** Does it make players feel "this is *my* summon/build"?
3. **Visibility:** Can players express or show this value socially?
4. **Curiosity:** Does it create a compelling next question/goal?

If a new feature fails most of these checks, it risks becoming content noise instead of retention fuel.

### Hook Questions for Design Reviews

- What unresolved desire does this feature create?
- What player story does this feature enable ("I built X and beat Y")?
- What changes in behavior after unlock (new decision, timing, combo, or strategy)?
- How is player identity visible to self and others?
