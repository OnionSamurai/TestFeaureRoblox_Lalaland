---
name: scope-layer-design
description: >-
  [Luau][Roblox][Architecture] Designs features by scope layer and data role so code stays
  object-shaped (plain types + single-purpose modules) without cross-scope bleed. Use when
  adding a feature, wiring two domains (battle + VFX, session + profile, shared vs server),
  extracting a "reusable" module, or when the user mentions scope, cross-feature, target
  vocabulary, attribute metadata, authority vs view, or preventing god-modules. NOT for
  product "is this worth it" (idea-refiner) or session↔profile drift fixes alone
  (session-profile-source-of-truth). Pair with package-docs for package picks.
disable-model-invocation: true
---

# Scope-layer design (data roles, clean boundaries)

Use when **designing or implementing** a feature that might touch more than one domain.
Goal: **share vocabulary, not authority** — each scope keeps its own resolver and writer.

Primary references:
- `Devlog/Guideline/Data-Roles-And-Scope-Glossary.md` — canonical terms (entity def, qualifier, discriminator, …)
- `Devlog/Feature/CoreLog/Battle-Content-Suite.md` §7.1 — authoritative vs shared/view
- `Devlog/Security/Module-Organization-Security.md` — shared vs server placement (`@shared-vs-server-security`)
- `Devlog/Feature/CoreLog/Battle-Targeting-Reorg-Architecture.md` — gameplay target vs VFX target
- `Devlog/Feature/VFX/Ochestrator-map.md` — asset attributes as orchestration metadata
- `Devlog/Feature/VFX/VFXReaction.md` — server gameplay vs client visuals
- `.cursor/skills/architecture/session-profile-source-of-truth/SKILL.md` — writer / mirror / boundary

## Fixed terms (do not invent synonyms)

| Term | Meaning |
|------|---------|
| **Scope** | A bounded context with **one writer** for a given fact (battle session, profile, client VFX, overworld zone, asset bundle). |
| **Data object** | Plain Luau **type + table** (or Instance attribute set) — not a fat god-class. Behavior lives in **small modules** that take data in, return data out. |
| **Vocabulary** | Stable shared **words** only (`self`, `ally`, `enemy`, `EmitDelay`) — no session lookups. |
| **Resolver** | Scope-local logic that turns vocabulary + intent into **legal entities** in that scope. |
| **Bridge** | Thin adapter at a scope **edge** (e.g. battle resolved target → VFX `spawnCFrame` payload). |
| **Subtle datatype** | Small enum/number on a **main data group** that routes behavior without duplicating the whole def (card `targetMode`, VFX attr `Target`, `EmitDelay`). |

## Data roles (assign every field)

Before writing code, label each piece of state/config:

| Role | Owns truth? | Typical location | Example |
|------|-------------|------------------|---------|
| **Authority** | Yes, in one scope | `src/server/<Domain>/` | `BattleSession.enemyByTargetId`, heal application |
| **Mirror** | No — copied from writer | Profile / snapshot / replicated attrs | `profile.Data.Battle.activeSummonId` |
| **Vocabulary** | N/A — shared words | `src/shared/<Domain>/` thin modules | `TargetKind`, `parseTargetMode` |
| **Presentation** | No — derived for UI/VFX | `src/shared/.../View`, client, asset attrs | Card labels, VFX `Target=hrp` |
| **Asset metadata** | No — authoring on instances | Attributes/tags on models | `EmitDelay`, `TrailBehavior` |
| **Bridge payload** | Intent only on wire | Remotes, effect events | `BattlePlayTargetPayload`, `play_vfx` event |

**Rule:** Authority never lives in `ReplicatedStorage.Shared` catalogs clients can edit in exploit scenarios.

## Two channels for subtle datatypes

Same *idea*, different storage — do not merge:

1. **Luau data fields** — gameplay rules, server defs (`targetMode`, `effects`, costs).
2. **Instance attributes** — client orchestration / Studio tuning (`Target`, `EmitDelay`, `ProfileId`).

If the **word** is shared but the **meaning** differs per scope (battle `ally` vs VFX `Target=self`), document both in the feature note; do not force one enum to resolve both.

## Scope checklist (run in order)

### 1) Name scopes involved

List each bounded context (e.g. Battle session, Profile, CardHand client, VfxManager, Overworld zone).
For each, name the **writer** for any state that appears in more than one place.

### 2) Draw the boundary

```text
Client intent → Remote (intent only) → Server resolver (authority) → Mirror/snapshot → Client presentation
```

- Remotes carry **IDs + intent**, not tunable math.
- Client VFX never decides damage, legality, or economy.

### 3) Classify new types/modules

For each proposed module, answer:

- Which **single scope** owns writes?
- Is it **pure** (no `Players`, no `BattleSession`)? If not, it is **not** shared vocabulary.
- Will a **second consumer** need the same pure part? If no → keep local to the scope.

### 4) Prefer extract shape

When cross-feature reuse is real:

```text
src/shared/<Vocab>/     -- types + parse helpers only (optional, thin)
src/server/<A>/         -- A's resolver + authority
src/server/<B>/         -- B's resolver + authority
src/shared/.../Bridge   -- optional edge adapters, no merged resolver
```

**Anti-patterns (reject or refactor):**
- One `TargetSystem` that knows battle session + respawn + VFX anchors.
- `require(Server...)` from `Shared` modules used by client.
- Duplicated parsers for the same string (`targetMode` in two files).
- Two writers for the same fact without mirror chokepoint.

### 5) Object shape (Luau)

- **Types** in `Types.luau` or next to the domain — plain exported types.
- **Defs** return frozen-ish tables; no hidden mutable singletons.
- **Resolvers** — `resolve(params) -> context | nil`; params include scope handle.
- **Effects/handlers** — one file per `effect.type`; registry maps string → module.
- **Janitor** at lifecycle boundaries (per character, per UI, per session hook).

Not required: class hierarchies, deep inheritance, generic "Manager" that does everything.

### 6) Cross-feature integration test

Ask before merging PRs:

| Question | Pass |
|----------|------|
| Can I delete scope B without breaking scope A's internal types? | Bridge is thin; no shared fat resolver |
| Does shared code `require` server-only paths? | No |
| Same attribute/field name — same meaning everywhere? | Documented or renamed |
| Who validates legality? | Exactly one server resolver per action |

## When to share vs keep local

| Share now | Wait |
|-----------|------|
| Pure type alias used on wire + in defs | Full resolver "for reuse later" |
| Parser for stable author strings (`Self+Allies`) | Second scope does not exist yet |
| `Types.luau` shapes replicated in snapshots | Feature-specific session lookups |

**Rule of two consumers** for `src/shared/` extraction — unless the type is already on the wire.

## Handoffs

| Situation | Use |
|-----------|-----|
| Session vs profile drift, KO revert | `session-profile-source-of-truth` |
| Asset load tier / bundle | `asset-batch-assignment` |
| Worth building / v1 slice | `idea-refiner` → `idea-tradeoff` |
| Package cleanup (Janitor, Charm) | `package-docs` |
| VFX tags, attrs, `VfxManager` wiring | `vfx-orchestrator-wiring` |
| Feature packing or Main.client startup | `feature-module-packing` |
| shared vs server module placement | `shared-vs-server-security` |
| New RemoteEvent / client intent wire | `remote-networking` |
| Where to put new module / bootstrap | `repo-folder-map` |
| Profile writes / join races | `data-service-profile` |
| Card effects / SkillExecutor | `skill-effect-pipeline` |

## Output format (when user asks for a design pass)

```markdown
## Scopes
- [scope]: writer for …

## Data roles
| Field / module | Role | Scope | Notes |

## Boundaries
- Intent on wire: …
- Authority: …
- Bridge: …

## Share or keep local
- Share: … (why: pure + N consumers)
- Keep local: … (why: scope resolver)

## Cross-scope risks
- [risk] → [mitigation]

## Suggested layout
[paths only if implementing]
```

## Repo examples (copy the pattern)

- **Vocabulary + resolver split:** `TargetPayloadSchema` (shared) vs `TargetResolver` (server battle).
- **Asset subtle types:** `Ochestrator-map.md` attrs; `TaggedVfxOrchestrator` ancestry read.
- **Bridge:** `play_vfx` effect → `BattleSkillVfxClient` → `VfxManager`.
- **Writer + mirror:** `SummonEquipService` chokepoint + `session-profile-source-of-truth`.
