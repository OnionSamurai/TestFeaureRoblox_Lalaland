---
name: game-balance-design-factory
description: >-
  [Game design][Luau-facing systems] Designs card-energy vs damage/status/pace factories only after loading
  `Devlog/Sketch/Game balance.canvas`. Use when tuning combat tempo, draw cadence, effect math, summon economy;
  keywords balance, tempo, card cost curves. Explicit @ mention required; skips canvas only if user supplies substitutes.
  NOT for HUD/UI scaling duplication issues—maximum-simplicity; NOT abstract ideation—idea-refiner.
disable-model-invocation: true
---

# Game Balance Design Factory

## Required First Step

Read `Devlog/Sketch/Game balance.canvas` before making any balance proposal.

Extract and map these signals into components:
- max energy and energy gain pressure
- card value vs energy cost
- draw loop (card pool + draw cooldown)
- equipment influence on card pool
- pace hardness tuning

If the canvas is missing or cannot be read, stop and ask the user for it.

## Scope

This skill covers:
- card energy cost vs card damage output
- status effect balancing for `Burn`, `Shock`, `Freeze`, `Poison`, `Slow`, `Curse`, `Stun`, `Bleed`, `Fear`
- player decision tempo targeting
  - advanced player target: around 5 seconds
  - beginner player target: around 10-15 seconds

Treat timing as design targets, not absolute hard constraints.

## Factory Components

Build balance proposals using these reusable components:

1. Energy Economy Component
- defines max energy, regeneration/earn rate, and scarcity windows
- checks if expensive cards are realistically playable

2. Card Value Curve Component
- defines expected value per energy band
- ensures higher energy cards deliver proportionally higher impact
- reserves a small set of low-cost "solver/reward" cards

3. Status Budget Component
- assigns power budget to each status effect
- converts status pressure into equivalent value that can be compared to raw damage
- uses `status-effects-reference.md` for default weighting

4. Draw and Cooldown Tempo Component
- controls draw frequency and pool quality
- prevents pacing collapse from over-draw or over-stall

5. Equipment-to-CardPool Modifier Component
- models how equipment and mod slots alter available cards
- limits runaway scaling from stacked modifiers

6. Player Segment Pace Component
- validates decisions for advanced and beginner timing bands
- adjusts readability, punishment, and recovery windows by segment

## Balance Workflow

Use this order:

1. Parse Inputs
- read `Game balance.canvas`
- collect any explicit user constraints (theme, progression, rarity, difficulty)

2. Define Baseline Card Set
- create candidate cards with:
  - role
  - energy cost
  - base damage
  - statuses
  - cooldown/draw interactions

3. Run Efficiency Check
- compare damage-per-energy across cards
- include status-equivalent value, not only raw damage

4. Run Tempo Check
- estimate average decision time and action cycle
- verify:
  - advanced target near 5 seconds
  - beginner target near 10-15 seconds

5. Run Stability Check
- stress test interactions:
  - high energy cards + draw acceleration
  - status stacking chains
  - equipment mod amplification

6. Emit Tuning Actions
- produce specific actions: buff, nerf, recost, retime, cap, or gate
- each action must include one-sentence rationale tied to component results

## Output Format

Use this template:

```markdown
# Balance Pass: [Feature Name]

## Canvas Signals
- [signal 1]
- [signal 2]

## Card Baseline
- [CardName]: cost [x], damage [y], statuses [..], role [..]

## Status Budget Notes
- [effect]: [weight/use note]

## Tempo Validation
- Advanced target (~5s): [pass/risk + note]
- Beginner target (10-15s): [pass/risk + note]

## Recommended Tuning
1. [action] - [reason]
2. [action] - [reason]
```

## Guardrails

- Do not output only "feels better/worse"; always tie decisions to components.
- Do not allow low-cost cards to dominate high-cost value bands.
- Do not tune status effects in isolation from draw tempo and energy economy.
- Keep terminology consistent: energy cost, damage output, status budget, tempo target.

## Additional Resource

For default status weighting and stacking guidance, read `status-effects-reference.md`.
