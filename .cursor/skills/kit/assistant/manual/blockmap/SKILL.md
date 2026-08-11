---
name: blockmap
description: >-
  [Architecture][Pre-code design] Turns a feature or mechanic idea into a blockmap — a server/client
  responsibility map of code blocks (state transitions), labeled data-flow arrows, engine-space (what NOT
  to code), trust boundaries, and cleanup closers — before any implementation. Use when the user says
  /blockmap, blockmap, "block map of code", "design the blocks", "map the architecture first", or asks how
  to split a mechanic across server/client before coding. Design-only: NOT for writing Luau
  (@roblox-orchestrator / implement after @skill-orchestrator), NOT for game-experience design (@expdesign), NOT for existing-code review
  (@code-review).
disable-model-invocation: true
---

# blockmap — Pre-Code Responsibility Map

Turn a mechanic ask into a **blockmap**: named code blocks, owners, labeled arrows, engine-space, and cleanup — so implementation starts with placement already decided. Design only; hand off via `@skill-orchestrator` (then implement or `@roblox-orchestrator`).

## Core definitions

| Term | Meaning |
|------|---------|
| **Block** | One owned **state transition** (spawn, release, settle, transact, reset). If describing it needs "and", split it. "X system" is never a block. |
| **Arrow** | Data crossing between blocks — label with the event name / replicated attribute / RemoteEvent payload. Unlabeled arrow = undecided contract = not done. |
| **Engine-space** | Work Roblox does automatically **between** blocks: physics network ownership & handoff, part sleep, replication, StreamingEnabled slicing, character physics. Mapped explicitly, never coded. |
| **Trust boundary** | The server/client split line. Lies-harmlessly (motion, VFX, UI timers) → client. Lies-cost-value (existence, inventory, currency, cooldowns) → server transaction. |
| **Closer** | The block that destroys what another block created (despawn watchdog, Janitor per lifecycle, reset). Every creator block must point to its closer. |

## Workflow

1. **Parse the ask** — mechanic, entities, their lifecycles (e.g. crystal: buried → loose → carried → displayed/sold).
2. **List state transitions per entity** — each transition is a candidate block.
3. **Assign columns** by the trust rule:
   - SERVER: registry (single source of truth data), lifecycle mutations, validated transactions, reset/regeneration, watchdogs
   - CLIENT: rendering/VFX from replicated data, input capture, intent RemoteEvent + presentation-only feedback (progress bars, prediction)
   - SHARED: config/constants/types both sides read — never authority
4. **Mark engine-space** — write down what the engine already handles for this mechanic and delete any candidate block that duplicates it (range-check ownership loops, manual replication, interpolation).
5. **Draw the map** — two columns, gap = engine-space, every arrow labeled. ASCII or mermaid.
6. **Fill the block table** (template below) — one row per block.
7. **Cross-check** (all must pass):
   - [ ] Every valuable state change goes through exactly one server transaction block (validate → mutate atomically)
   - [ ] Every client presentation of a check (hold bar, cooldown) has the authoritative re-check server-side
   - [ ] Every creator block names its closer; runtime connections/instances/threads → Janitor (`@janitor-cleanup` rule)
   - [ ] One registry per entity type; validation and reset are table operations, not world scans
   - [ ] No block codes engine-space; overrides (`SetNetworkOwner`) listed as exceptions with a reason
   - [ ] Concurrent access resolved by server ordering (first request wins, second fails gracefully)
8. **Output** fixed layout below. Offer: save as Devlog note under the feature, or proceed via `@skill-orchestrator`.

## Output layout (fixed order)

```markdown
# [Mechanic] — Blockmap

## Entities & lifecycles
(entity: state → state → state)

## Map
(two-column ASCII/mermaid; engine-space gap marked; arrows labeled)

## Block table
| Block | Owner | Trigger (in) | Mutates | Emits (out) | Closer |
|-------|-------|--------------|---------|-------------|--------|

## Engine-space (do NOT code)
(- item — what the engine does, why no block needed; overrides + reason)

## Trust boundary notes
(what may lie / what must not; each transaction's validation list)

## Cleanup plan
(creator → closer pairs; Janitor lifecycles)

## Open contracts
(unlabeled arrows / undecided payloads to resolve before coding)
```

## Reference example (loot lifecycle)

```
SERVER                                     CLIENT
[Registry: id,pos,tier,attrs]              [Render/VFX from replicated attrs]
[Spawn: seed → anchored parts]             [Interaction UI: prompt + hold bar]
[Release: unanchor on mined]                        |
   ── engine-space: ownership, sim,                 |
      handoff, sleep, streaming ──                  |
[Settle watchdog: N sec/sleep →                     |
   re-anchor or despawn (Janitor)]                  |
[Pickup transaction ◄── RemoteEvent "pickup id" ────┘
   validate exists/range/capacity/held → atomic delete + inventory]
[Reset: destroy folder → reroll seed → Spawn]
```

Worked full example: `Devlog/Kit/Sketch/Game ideas/Mine-a-Mountain-Reference.md` §4; universal patterns: `Devlog/Kit/Teachnique/Design/Resource-Loop-Showcase-Design.md` (Pattern 5).

## Pair with

- `@scope-layer-design`, `@shared-vs-server-security`, `@remote-networking` — column/placement depth when the map moves to code
- `@exploit-checklist` — audit transaction blocks
- `@expdesign` — if the ask is experience/feel, not code structure

## Guardrails

- Never emit implementation Luau — map only.
- Never place a block in engine-space; the anti-pattern to catch is "get player range → assign ownership → simulate → hand over" written as user code.
- A blockmap without closers or with unlabeled arrows is incomplete — say so rather than hand-waving.
