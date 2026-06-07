---
name: vfx-orchestrator-wiring
description: >-
  [Luau][Roblox][VFX] Wires client VFX orchestrators — VfxManager registration, CollectionService
  tags, orchestration attributes (EmitDelay, Target, TrailBehavior), ancestry inheritance, and
  battle→client payload bridges. Use when editing TaggedVfxOrchestrator, TaggedTrailSpiralOrchestrator,
  TrailDirector, VfxManager.register, new VFXset attributes, BattleSkillVfxClient,
  or when the user mentions orchestrator map, VFX wiring, EmitDelay, TargetFollow, trail profile.
  Read Devlog/Feature/VFX/Ochestrator-map.md first. NOT for FireAllClients/FireClient (vfx-broadcast)
  or gameplay target legality (battle TargetResolver).
disable-model-invocation: true
---

# VFX orchestrator wiring

Client-side **presentation orchestration** only. Gameplay outcomes stay on server.

**Canonical map (read before changing attrs/tags):**
`Devlog/Feature/VFX/Ochestrator-map.md`

**Related:**
- `Devlog/Guideline/Data-Roles-And-Scope-Glossary.md` — orchestration attribute vs qualifier
- `Devlog/Feature/VFX/Skill-VFX-Manager-Flow.md` — payload shape after remote receive
- `Devlog/Feature/CoreLog/Battle-Targeting-Reorg-Architecture.md` — battle target vs VFX `Target`

## Role boundary

| Layer | Owns | Modules |
|-------|------|---------|
| Server gameplay | Damage, heal, legality, spawn positions | `SkillManager`, `StateManager`, `play_vfx` |
| Client bridge | Map resolved target → `spawnCFrame` / payload | `BattleSkillVfxClient`, `SkillOrchestratorVfxUtil` |
| Client orchestration | Clone, schedule, follow, trail route | `VfxManager`, `TaggedVfxOrchestrator`, `TrailDirector` |
| Asset tree | **Orchestration attributes** on models | Studio-authored on `VFXset` hierarchy |

**Never** put combat legality (who can be hit, HP changes) in Instance orchestration attributes.

## Entry flow (canonical)

```text
Server effect/event → Remote (payload) → Client bridge → VfxManager.play(vfxId, payload)
  → Tagged*Orchestrator → read tags/attrs on asset tree → clone/schedule → TrailDirector (optional)
```

Registered `vfxId` keys today: `TaggedVfxOrchestrator`, `TaggedTrailSpiralOrchestrator`, `TrailSpiral`.

Registration chokepoint: `src/client/ui/CardHand/VfxClientOrchestratorRegister.luau` (call `ensure()` before play).

Shared implementations: `src/shared/vfx/VFXcontroller/`.

## Tags (identity / graph)

| Tag | Role |
|-----|------|
| `VFXset` | Root selection for tagged orchestrators (default `tagName`) |
| `TrailSpiralProfile` | Profile layer inside a `VFXset` |
| `TrailBeam` | Template/mover fallback + trail follower selection |
| `testVFX` | Dev click trigger only |
| `orbit` | Optional preview mover path |

**Rule:** New orchestrator paths use **CollectionService tags** for *which instances participate* — not string names alone.

## Orchestration attributes (wiring only)

PascalCase on Instances. Document new attrs in `Orchestrator-map.md` §3.

### Profile / routing

| Attribute | Purpose |
|-----------|---------|
| `ProfileId` | Match live profile model to payload `profileId` |
| `TrailTemplateName` | Clone source under ReplicatedStorage |
| `TrailProfileId` / `TrailProfileTag` | Test-click selectors → payload |
| `TrailBehavior` | **Discriminator:** `TrailSpiral` vs `TrailSpiral_heal` |

### Timing (layered)

| Attribute | Read mode | Notes |
|-----------|-----------|-------|
| `EmitDelay` | **Accumulate** up ancestry (`TaggedVfxOrchestrator`) | Parent + child delays stack |
| `EmitDuration` | Inherit nearest | Active window / cleanup scheduling |
| `EmitCount` | Inherit nearest | Clones per root, cycles per profile, or burst per emitter |
| `SoundDelay` / `SoundDuration` | Same family as emit timing | Audio schedule |

Do **not** document motion/tuning attrs (radius, speed, color) in the orchestrator map — those are component styling, not wiring.

### Target (visual anchor — not battle faction)

| Attribute | Purpose |
|-----------|---------|
| `Target` | `hrp`, `humanoidrootpart`, `character`, `self`, `player` |
| `TargetFollow` | `true`/unset = follow; `false` = use `spawnCFrame` snapshot |

Resolved by `src/shared/vfx/VFXcontroller/TargetResolver.luau`. Inherited/copied to clones when missing.

**Not the same as** battle `selectionKind` / `targetMode` — bridge at `BattleSkillVfxClient`, not in `TargetResolver`.

## Checklist (adding or changing wiring)

### 1) Classify the change

- **New `vfxId`?** → Register in `VfxClientOrchestratorRegister` + add handler module under `VFXcontroller/`.
- **New tag?** → Update `Orchestrator-map.md` §2 with relation chain.
- **New orchestration attribute?** → §3 table + implement read in orchestrator (inherit vs accumulate).
### 2) Attribute read pattern

Pick one per attribute (match existing orchestrators):

- **Accumulate** — sum numeric attrs walking up tree (`EmitDelay`).
- **Inherit nearest** — first non-nil walking up (`Target`, `EmitCount`).
- **Propagate to clone** — copy missing attrs onto spawned instance (`TargetResolver.applyResolvedTargetAttributes`).

### 3) Payload contract

Server / bridge payload fields commonly include:

- `tagName`, `sourcePath`, `spawnCFrame`, `preferResolvedTarget`
- `profileId`, `profileTag` (trail)
- `resolvedAllyUserId`, `resolvedSummonEntityId`, `resolvedEnemyTargetId` (battle bridge)

Bridge resolves presentation anchors from payload fields above. Server remote policy: `@vfx-broadcast`.

### 4) Cleanup

- Use **Janitor** for connections, clones, delayed tasks tied to a play session — see `Devlog/Tooling/package-docs/janitor.md`.
- Orchestrators schedule with `task.delay`; ensure destroy/cancel on parent teardown.

### 5) Update the map

Any new tag, `vfxId`, or orchestration attribute → **edit `Orchestrator-map.md`** in the same PR.

## Anti-patterns

- Gameplay damage/heal decided from `Target` attribute on a VFX part.
- New attr for radius/speed mixed into orchestrator map (keep in trail component tuning).
- `VfxManager` as replication transport — remotes replicate; each client calls `play` locally.
- Battle `TargetResolver` imported into VFX orchestrators for legality.
- Duplicate attribute name with different read semantics without documenting layer scope.

## Handoffs

| Task | Skill / doc |
|------|-------------|
| Battle who-can-be-targeted | `Battle-Targeting-Reorg-Architecture` + server `TargetResolver` |
| Effect composition on cards | `Skill-System-Architecture` |

## Output format (when user asks for a wiring plan)

```markdown
## vfxId / registration
- …

## Tags
- …

## Orchestration attributes (new/changed)
| Attribute | Read mode | Layer | Purpose |

## Payload bridge
- Server emits: …
- Client maps to: …

## Files to touch
- …

## Orchestrator-map.md updates
- §…
```
