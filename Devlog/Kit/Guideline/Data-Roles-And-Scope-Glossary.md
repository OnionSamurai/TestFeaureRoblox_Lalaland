---
title: "Data roles and scope glossary"
date: 2026-06-07
doc_type: guideline
status: active
tags:
  - devlog/guideline
  - architecture
related:
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/CoreLog/Battle-Content-Suite]]"
  - "[[Feature/CoreLog/Battle-Targeting-Reorg-Architecture]]"
  - "[[Feature/VFX/Ochestrator-map]]"
---

# Data roles and scope glossary

Canonical terms for **assigning fields and Instance attributes** without cross-scope conflict.

**Use with:** Cursor skill `@scope-layer-design` (design checklist) · this note (definitions + examples).

**One-line rule:** Authority in defs, intent on the wire, orchestration on the asset tree, vocabulary shared only when pure.

---

## Core glossary

| Term | Definition |
|------|------------|
| **Entity def** | Authoritative server record for one game object (card, monster, zone, summon). Keyed by stable ID; registry exposes `get(id)`. |
| **Qualifier** | Config field that constrains **who / where** something applies. Does not pick the handler by itself. |
| **Discriminator** | Config field that selects **which code path** runs (registry key, runtime category). |
| **Orchestration attribute** | Instance attribute on an asset tree for **presentation wiring** (delay, follow, behavior switch). Not gameplay authority. |
| **Controlled vocabulary** | Shared closed set of string literals (e.g. `self`, `ally`, `enemy`). Pure types + parsers only — no session lookups. |
| **Payload** | Intent or snapshot crossing a **scope boundary**. Carries IDs and choices; is not the writer of truth. |

---

## Data roles (authority)

| Role | Owns truth? | Typical location |
|------|-------------|------------------|
| **Authority** | Yes, in one scope | `src/server/<Domain>/` |
| **Mirror** | No — copied from writer | Profile fields, replicated snapshots |
| **Vocabulary** | N/A — shared words | Thin `src/shared/` modules |
| **Presentation** | No — derived | Client UI, VFX orchestrators, asset attrs |
| **Bridge** | Intent at edge only | Remotes, effect events between domains |

See **[[Feature/CoreLog/Battle-Content-Suite]]** §7.1 for authoritative vs shared/view split.

---

## Naming patterns (Luau)

| Suffix / pattern | Role | Example |
|------------------|------|---------|
| `*Def` | Entity def | `cardDef`, `zoneDef` |
| `*Mode` | Qualifier (allowed interaction) | `targetMode = "Self+Allies"` |
| `*Kind` | Discriminator (chosen category) | `selectionKind = "ally"` |
| `*Type` | Discriminator (handler key) | `effect.type = "heal_flat"` |
| `*Id` | Stable identity reference | `enemyTargetId`, `vfxSetId` |
| `*Payload` / `*Snapshot` | Boundary DTO | `BattlePlayTargetPayload` |

PascalCase on Instances (`EmitDelay`, `TrailBehavior`) = **orchestration attributes** (Studio-facing).

---

## Repo examples

### Qualifier (who / where)

- Card `targetMode = "Self+Allies"` — player may target self or allies when playing the card.
- Effect `targetType = "self"` on `play_vfx` — VFX spawn hint for where the effect should appear.

### Discriminator (which path)

- `selectionKind = "enemy" | "ally" | "self" | "free"` on play intent.
- `effect.type = "heal_flat" | "play_vfx" | …` in **[[Feature/CoreLog/Skill-System-Architecture]]**.

### Orchestration attribute (asset tree)

From **[[Feature/VFX/Ochestrator-map]]**:

- `Target`, `TargetFollow` — visual follow / anchor
- `EmitDelay`, `EmitDuration`, `EmitCount` — timing and burst scheduling
- `TrailBehavior` — routes to `TrailSpiral` vs `TrailSpiral_heal`

### Controlled vocabulary

- Battle faction words: `self`, `ally`, `enemy`, `free` (today in `TargetPayloadSchema`; extract to `TargetKind` when a second domain needs the same literals).

### Payload (boundary)

- Client → server: `BattlePlayTargetPayload` (intent).
- Server → client: `BattleStatePayload` (snapshot).
- Server → client VFX: resolved target metadata + `spawnCFrame` bridge (**[[Feature/CoreLog/Battle-Targeting-Reorg-Architecture]]**).

---

## Two channels — do not merge

| Channel | Storage | Good for |
|---------|---------|----------|
| **Luau fields** on entity defs | Server data modules | Rules, costs, qualifiers, effect lists |
| **Instance attributes** on models | Replicated / Studio assets | Client orchestration, artist tuning |

Same **word** can mean different things per scope (battle `ally` ≠ VFX `Target=self`). Document both or rename — do not force one resolver for both.

---

## Assignment checklist

Before adding a field or attribute, answer:

1. **Which scope owns truth?** (battle session, profile, client VFX, …)
2. **What role is it?** (qualifier, discriminator, orchestration attribute, payload field)
3. **Will another scope only read it?** → mirror or bridge — not a second writer
4. **Is the literal set shared?** → controlled vocabulary only if pure + 2+ consumers

> [!warning] Anti-patterns
> - One module that validates battle targets **and** resolves VFX anchors.
> - Gameplay legality stored only on client asset attributes.
> - Duplicated parsers for the same author string (`targetMode` in two files).
> - `require(Server…)` from shared modules used by the client.

---

## Cursor skills by scope

Skills live under **`.cursor/skills/<category>/`** — index: **`.cursor/skills/README.md`**.

### Architecture

`@repo-folder-map` · `@feature-module-packing` · `@shared-vs-server-security` · `@remote-networking` · `@data-service-profile` · `@session-profile-source-of-truth` · `@scope-layer-design`

### Features

`@skill-effect-pipeline` · `@vfx-broadcast` · `@vfx-orchestrator-wiring` · `@asset-batch-assignment` · `@roblox-hud-1080p` · `@game-balance-design-factory`

### Coding practice

`@package-docs` · `@testez-spec` · `@sensitive-debug-triage` · `@updatedoc`

Full table: **[[Guideline/Feature-Package-Devlog-Organization#Cursor skills by scope]]**

## Related

- **Design pass (cross-feature):** `@scope-layer-design`
- **Docs:** **[[Security/Module-Organization-Security]]** · **[[Feature/VFX/Ochestrator-map]]** · **[[Feature/CoreLog/Skill-System-Architecture]]**
- **Targeting layers:** **[[Feature/CoreLog/Battle-Targeting-Reorg-Architecture]]**
