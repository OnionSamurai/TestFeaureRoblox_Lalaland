---
name: gameidea
description: >-
  [Game design][Ideation] Generates and expands game pitches in Comic Property Mutation (CPM) flavor —
  one silly verb that rewrites body/world properties, locks after a stage, then stacks readable tricks
  and NPC power-solver quotas. Use when the user says gameidea, @gameidea, game ideas, pitch list,
  cooking dungeon, wish RNG, inflate balloon, make a rocket, mutation comedy, frog curse, property
  lock-in, or wants absurd tactile mischief pitches. Primary note
  `Devlog/Kit/Teachnique/Design/Comic-Property-Mutation.md`.   NOT for idea worth/pressure-test
  (@idea-refiner), tradeoffs (@idea-tradeoff), foundation-only simplify (@coreloop), or full experience pipeline (@expdesign).
disable-model-invocation: true
---

# Gameidea — Comic Property Mutation pitches

Generate **game idea lists / one-pagers** in the **Comic Property Mutation (CPM)** flavor. Source of truth: `Devlog/Kit/Teachnique/Design/Comic-Property-Mutation.md` (and [reference.md](reference.md) seed bank).

## When to use

- User asks for **game ideas**, pitches, or `@gameidea` / **gameidea**
- Seeds like cook / wish / inflate / rocket / frog / mutation / trick grief
- Ideation **before** refine / expdesign / build

## Required workflow

1. **Read** `Devlog/Kit/Teachnique/Design/Comic-Property-Mutation.md` if not already in context (do not invent a different flavor).
2. **Parse the ask** — count of pitches, any forced verb, Roblox/multiplayer assumed unless said otherwise.
3. **Fill all five slots** per pitch (incomplete if any empty):

```
1. VERB        — one physical / ritual act (cook, wish, inflate, rocket…)
2. TEMP TOOL   — short-lived ability or ingredient outcome
3. PROPERTY    — body / aura / gear rewrite (fat, aged, cursed, divine, ears…)
4. LOCK-IN     — when it sticks (end of stage, receipt, kiln, wish tax)
5. ABUSE LOOP  — stacking comedy (mana pool, quotas, PvP tricks)
```

4. **Pass tests** — silhouette change, witnessable trick, quota joke, stage rewrite, stack greed (see source doc). Prefer **named properties over pure stats**.
5. **Output** using the format below. Offer next: `@coreloop` (simplify Loop + Vibe + Narrative) → `@idea-refiner` → `@idea-tradeoff` → `@expdesign` for a hot seed.

## Mood & brag

- Mood words (pick ~3): absurd · tactile · greedy · mischievous · divine-cursed · carnival
- Brag shape: *"I cooked the divine stew, grew elf ears, and frogged the whole market."*

## Trick kit (default mischief verbs)

Set on fire · Freeze · Wind sweep · Frog curse · Glue/stick · Inflate/launch · Rename/label · Mana-leak hazard  

Every trick: **readable in 1 second**, **funny when it fails**.

## Output format

### List mode (default)

```markdown
# Gameidea — CPM pitches

Mood: <3 words>

## Pitches
1. **<Name>** — <1-line fantasy>
   - VERB:
   - TEMP TOOL:
   - PROPERTY:
   - LOCK-IN:
   - ABUSE LOOP:
   - Brag: "<phrase>"

(repeat…)

## Hot pick (optional)
- <name> — why it fits Roblox / witness comedy
- Next: @coreloop (foundation) or @idea-refiner or @expdesign
```

Keep each pitch **3–6 lines** unless the user asks for one-pagers.

### Expand mode (one seed)

When the user picks a seed, emit a **mini master card**:

```
SENTENCE / MIRROR / SCARCITY / GENEROSITY / QUESTION / UNBUYABLE
```

Then suggest `@coreloop` for foundation lock, or `@expdesign` for the full pipeline — do not run Gate 1–2 unless asked.

## Scope guard

| This skill does | This skill does NOT |
|-----------------|---------------------|
| CPM-flavored pitch lists + mini cards | Worth / depth pressure-test → `@idea-refiner` |
| Enforce 5-slot recipe + pass tests | v1 tradeoffs → `@idea-tradeoff` |
| Point at seed bank / Devlog note | Foundation Loop+Vibe+Narrative → `@coreloop` |
| | Full expdesign gates → `@expdesign` |
| | Luau / systems build |

## Guardrails

- Do not drift into generic “idle / simulator / +ATK” pitches without silhouette mutation.
- Do not skip ABUSE LOOP or LOCK-IN.
- Prefer shipping fantasy: **verb → visible property → one trick → one quota**.
- If user wants a different flavor, say so and either adapt slots explicitly or stop CPM framing.
