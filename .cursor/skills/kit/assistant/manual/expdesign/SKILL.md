---
name: expdesign
description: >-
  [Game design][Experience-first] Runs the full experience-design pipeline from Devlog/Kit/Teachnique/Design docs.
  Gate 1: First-Gate-Game-Design (keep-living, motive split, dopamine, progressive unit, teaching, narrator).
  Gate 2: Session-Shape-Polish-Gate (join shape, organize, enhance — direct-join vs lobby, sync, estate, polish).
  Gate 3: Economy-Pay-Gate-Game-Design (premium lens pay — sounds P2W, content still lived). Then control,
  obstacles, theme, UI, mood, pacing, upgrade, economy balance, message, offers, flex/brag, timeline/sync,
  brag phrases, expression design. Use when the user says /expdesign, "design me a game", "experience design",
  Roblox casual multiplayer, brag phrase, expression design, or wants SENTENCE through EXPRESSION cards filled.
  NOT for Luau implementation (@skill-orchestrator then implement / @roblox-orchestrator), raw pitch lists
  (@gameidea), simplified foundation-only (@coreloop), or idea worth (@idea-refiner).
disable-model-invocation: true
---

# expdesign — Experience-First Game Design Pipeline

Turn a one-line game ask into a full experience design by **reading the source docs** and filling their cards. Docs are source of truth — do not design from memory when a doc covers the topic.

## Source doc registry (read before designing)

All under `Devlog/Kit/Teachnique/Design/`. **Step 0: glob the folder** and verify every file below exists. If missing, tell the user before proceeding.

| Doc | Owns pillars |
|-----|--------------|
| **`Core-Loop-Foundation.md`** | **Optional early entry (`@coreloop`)** — simplify Loop + Vibe + Narrative before polish. Not a substitute for full Gate 1 / Vibe / Gate 2–3 below. |
| **`First-Gate-Game-Design.md`** | **Gate 1 (root)** — motive split, keep-living purpose, clear+effortless action, dopamine sell, progressive unit, embedded teaching, weird rewards, narrator flow. **Must pass before Vibe lock / Gate 2.** |
| **`Vibe.md`** | **Vibe → Theme pointer** after Gate 1 — mood weather, alive slices, generosity feel; locks theme costume before systems / Gate 2. |
| **`Session-Shape-Polish-Gate.md`** | **Gate 2 (Session Shape / Polish)** — join shape (direct vs lobby), picker vs run, timeline sync, estate, reset rhythm, enhance same fantasy. **Must pass before Gate 3.** |
| **`Economy-Pay-Gate-Game-Design.md`** | **Gate 3 (Economy / Pay)** — premium lens monetization; sounds 950% P2W; content still lived; starter pack contract; UNBUYABLE brag noun. **Must pass before other design docs.** |
| `Experience-Design-Extraction.md` | Master card: SENTENCE, MIRROR, SCARCITY, GENEROSITY, QUESTION, OFFER, UNBUYABLE, BOUNDARY, ABSENCE, TIMELINE, EXPRESSION |
| `Control-Game-Feel.md` | Game control |
| `Obstacle-Challenge-Design.md` | Obstacle design |
| `Theme-Mood-UI-Guide.md` | Theme, mood, UI guide, message (after Vibe lock) |
| `Pacing-Rhythm.md` | Game pacing |
| `Upgrade-Progression.md` | Upgrade |
| `Economy-Balance.md` | Economy, economy balance, game balance (tuning after Gate 3 contract) |
| `Offer-Monetization-Framework.md` | Offers depth (emotion lanes, catalog — after Gate 3) |
| `Session-Estate-Boundary.md` | Boundary (Roblox estate) |
| `Experience-Timeline-Sync.md` | **Timeline** — match / session / world / **ambient** sync; server owns theater |
| `Expression-Brag-Design.md` | **Brag phrases**, expression toolkit, **what-if** hook seeds |
| `Resource-Loop-Showcase-Design.md` | Resource loops, bottleneck rotation, showcase flex (when gather/harvest fantasy) |

Full game design → **Gate 1 → Vibe lock → Gate 2 Session Shape → Gate 3 Pay**, then read **all** remaining docs. Quote doc rules over loose paraphrase.

## Workflow

1. **Parse the ask** — reference game, twist, platform (default: Roblox mobile-first). If the ask is foundation-only (simplify loop/vibe/narrative before polish), hand off to `@coreloop` instead of running this full pipeline.
2. **Verify docs** (registry).
3. **First Gate (root)** — read `First-Gate-Game-Design.md`; fill its checklist. **Stop if any pillar fails or blurs.** (If `@coreloop` already locked a thin foundation, expand into full eight pillars here — do not skip.)
4. **Vibe lock (theme pointer)** — read `Vibe.md`; fill vibe weather → theme costume + alive slices. **Stop if theme is only “looks cool” or fights Gate 1.**
5. **Session Shape / Polish Gate** — read `Session-Shape-Polish-Gate.md`; lock join shape, sync, estate, reset, enhance pass. **Stop if shell fights the verb.**
6. **Economy / Pay Gate** — read `Economy-Pay-Gate-Game-Design.md`; fill premium-lens checklist (sounds P2W / lived content / UNBUYABLE / starter SKU). **Stop if pay skips the movie.**
7. **Extract reference** — fill master card for reference game first.
8. **Design the twist** — refit every pillar; twist must change *meaning*, not just skin. Keep Gate 1 / Vibe / Gate 2 / Gate 3 answers coherent with the twist.
9. **Timeline pass (Roblox)** — if casual/single-run + social hub: default **Ambient sync** unless user asks for match/session. Fill: SYNC MOMENT, SHARED vs PERSONAL, SERVER OWNS vs PLAYER OWNS. (Often already named in Gate 2 — deepen here.)
10. **Expression pass** — design **brag phrases** (invite / brag / flex); fill **Hook seed** (good alone); fill **What-if** (seed → overpower question → hook); build **expression ladder** with witness tiers. Separate gameplay fairness from expression excess.
11. **Cross-check** load-bearing chains:
   - First Gate progressive unit ↔ SENTENCE noun / SCARCITY noun
   - Vibe → Theme pointer coherent with SENTENCE noun / brag imagery
   - Gate 2 join shape ↔ TIMELINE / BOUNDARY
   - Pay Gate UNBUYABLE ↔ OFFER (premium lens only)
   - Obstacle ↔ Control (every obstacle answered by a verb)
   - SENTENCE noun = SCARCITY noun; UNBUYABLE in offers
   - Max 2 economy shapes (fast + slow)
   - Message aligned (economy / failure / flex)
   - Address-brag → session estate ([[Session-Estate-Boundary]])
   - Casual multiplayer → ambient timeline + flex witnesses ([[Experience-Timeline-Sync]])
   - What-if hook has good **seed alone** + visible tiers for strangers ([[Expression-Brag-Design]])
12. **Output** fixed layout below (Gate 1 → Vibe → Gate 2 → Gate 3 first).
13. Offer: save Devlog note, or `@idea-refiner`.

## Output layout (fixed order)

```markdown
# [Game name] — Experience Design

One-line pitch (designed brag phrase):

## First Gate (root)
(source→play motive split / purpose keep-living / action feel / dopamine sell / progressive unit / embedded teaching / weird reward / narrator flow — from First-Gate-Game-Design.md)

## Vibe lock (theme pointer)
(3 mood words / theme costume / vibe→theme pair / alive slices / sound bed — from Vibe.md)

## Session Shape / Polish Gate
(join shape / lobby container / timeline sync / estate / reset / enhance — from Session-Shape-Polish-Gate.md)

## Economy / Pay Gate (premium lens)
(sounds P2W / actually lens / UNBUYABLE / starter SKU / free path — from Economy-Pay-Gate-Game-Design.md)

## Master card
(SENTENCE / MIRROR / SCARCITY / GENEROSITY / QUESTION / OFFER / UNBUYABLE / BOUNDARY / ABSENCE / TIMELINE / EXPRESSION)

## Timeline & multiplayer sync   ← Experience-Timeline-Sync card
## Game control
## Obstacle design
## Theme & mood
## UI guide
## Game pacing
## Upgrade
## Economy
## Economy & game balance
## Message
## Offers
## Brag phrases                  ← invite / brag / flex lines
## Hook seed                     ← smallest good-alone unit; mastery/lottery hook tense; seed test
## What-if design                ← seed → what-if question → hook question → generous path
## Expression design              ← what-if ladder + witness tiers + gameplay vs spectacle split
## Flex / brag                    ← showcase surfaces, 5-second read
```

Card-shaped sections. Concrete numbers (retry sec, coins/run, witness tier levels).

## Timeline quick pick (Roblox)

| If the game feels like… | Archetype | Server owns | Player owns |
|-------------------------|-----------|-------------|-------------|
| Flappy / Subway run + hangar | **Ambient** | Hub slots, ghosts, ambient | Personal run, PB, flex pad |
| 99 Nights squad | **Session** | Shared night clock | Gear inside night |
| Arena fighter queue | **Match** | Round, countdown | Match loadout |
| Open town MMO-like | **World** | Geography (heavy; rare on Roblox) | Character |

**Never** queue a 30-second arcade run unless user explicitly wants match sync.

## Expression quick pick

| Seed | What-if dream | Brag phrase shape |
|------|---------------|-------------------|
| One jet | Hundred-jet hangar wall | "I have a hundred jets" |
| One engine VFX | Screen-whiteout ultimate | "My engine whites out the screen" |
| One egg | Thousand-egg stack | "My stack touches the sky" |
| One coin pile | Skybox-height pile | "My money pile hits the sky" |
| One ice projectile | Thousand-projectile storm | "I unlocked the storm ultimate" |

Gameplay stays fair; expression tiers sell status / identity.

## Example

> `/expdesign flappy jet`

→ Flappy = ambient timeline (instant run), session-estate hangar, mastery+social hooks, brag phrase *"I flew 4.2 km in the Void-runner"*, expression ladder: stock jet → neon trail (nearby) → hundred-jet wall (plot) → whiteout engine cosmetic (hub event).

## Guardrails

- Docs win over memory.
- **Never skip Gate 1, Vibe lock, Gate 2, or Gate 3** on "design a game" / `/expdesign` — First Gate → Vibe → Session Shape / Polish → Economy / Pay are the root of all design.
- Don't skip timeline/expression on Roblox casual asks.
- This skill designs only — not `@coreloop` (foundation-only), `@idea-refiner`, `@idea-tradeoff`, `@skill-orchestrator`.
- Register new `Teachnique/Design/*.md` files in the table above.
