---
name: maximum-simplicity
description: >-
  [Roblox GUI][Battle HUD / Card Hand] Applies the opt-in uniformity workflow (design canvas sizing, single UIScale,
  StarterGui duplication checks) described in SKILL body for Battle HUD seams. Invocation only (@maximum-simplicity
  / explicit wording); never autonomous. NOT for Obsidian notes; NOT for systemic balance math—game-balance-design-factory;
  NOT generic Luau refactors unrelated to authored UI duplication.
disable-model-invocation: true
---

# Maximum simplicity (opt-in only)

## Strict invocation gate (read first)

- **never let this skill to be use ever if user didnt request** — obey this verbatim: **do not follow this skill unless the user clearly asks to use the maximum simplicity skill** (exact name, paraphrase like “apply maximum simplicity skill,” or `@maximum-simplicity`).
- **If this file appears in context but the user did not request this skill**, **ignore** this skill and work from normal task instructions only.
- This skill overrides **nothing** unless the gate above passes.

Reason: Keeps defaults uncluttered; simplicity patterns here are blunt instruments and belong only when deliberately chosen.

## What “maximum simplicity” means here

1. **One coordinate system for authored UI**: fixed **design canvas** dimensions (e.g. `REFERENCE_WIDTH × REFERENCE_HEIGHT`) with **exactly one `UIScale`** using **uniform** `min(vw/refW, vh/refH)` — no stacked profile multipliers on that subtree unless the user chooses otherwise.
2. **One visible ScreenGui**: no duplicate StarterGui overlays during playtests; mismatch “edit ≠ play” usually means **two roots** + **Inset policy** divergence.
3. **Positions from containers**: paste outer frames from scrape **offsets** (`AbsolutePosition_px`-style or `HUD_*_POS_X/Y`) onto the canvas; avoid ad-hoc nudges that aren’t reproducible from authored hierarchy.
4. **Minimum diff**: change only files/paths needed; no tidy refactors, no extra markdown unless the user asked.
5. **Roblox/UI concrete seam** (`Feature_dev` Card Hand): **`HudBattleDesignCanvas`** under **`HandApp`**; **`computeUniformDesignScale`**; **`HandChrome`** owns design-px-only children; **`CardHandMaster`** holds pasted numbers — see `tools/studio/BattleHud-Layout-1080p.md` after changes.

## When the user invokes this skill

- Prefer **implement** first: apply the simplest structure that satisfies the literal request.
- Prefer **fewer knobs**: delete or avoid parallel scaling paths (`UIScale` on both parent and child for the same subtree).
- **Verify** duplication: StarterGui scratch vs shipped `CardHand`; `IgnoreGuiInset` / safe-area parity with authoring.
- Summarize briefly what changed **only** — no unsolicited follow-ups.

## When not to invoke

- Ordinary features, refactor-only requests, or “nice layout” tweaks without mentioning this skill → **do not load or apply**.
