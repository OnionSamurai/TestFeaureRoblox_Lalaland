---
name: feature-routing
description: >-
  [Assistant][Routing] Before implementing Luau under src/**, runs Frame → State → Manifest → Route → Load
  → Plan → Implement. User or agent labels chat work state (new-feature, wiring, vfx, network, ui, profile,
  mocktest, idea-only). Resolves feature manifests under Devlog/Feature/** (src_roots → skills + primary_doc),
  then loads architecture + coding-practice baseline plus features/ skills from manifest + state map. Use when
  implementing, adding files, wiring, or editing src/server|client|shared; keywords build, placement, handoff,
  manifest, state. NOT for quiz/explain-only or idea-refiner without implementation. Replaces guideline-handoff.
---

# Feature routing (state + manifest + guidelines)

One router for implementation work. **Three inputs:**

1. **Chat state** — what kind of work (user label or Step 1 inference)
2. **Feature manifest** — per-feature index in `Devlog/Feature/**` (if `src_roots` match)
3. **Guideline layers** — `architecture/` + `coding-practice/` per **`Devlog/Guideline/Guideline-Skills-Registry.md`** (authoritative lists and triggers)

---

## Chat states (vocabulary)

User may open with: `State: new-feature` or `State: wiring | Feature: Battle`

| State | Meaning |
|-------|---------|
| `new-feature` | New files, feature folder, bootstrap |
| `wiring` | Hook existing modules, remotes, glue |
| `vfx` | VFX witness, orchestration, skill VFX |
| `network` | Remotes, replication, Networker |
| `ui` | Client HUD, layout, 1080p |
| `profile` | Save, session↔profile, DataService |
| `mocktest` | Prototype harness |
| `animation` | Animation assets / tracks (manifest cites Devlog; no dedicated skill yet) |
| `idea-only` | Refine scope — `@idea-refiner`, no impl pipeline |

If state is missing, infer from Step 1 Frame and ask one clarifying line only when ambiguous.

---

## Step 0 — Triage

**Skip** for: quiz, explain-only, idea-only (no `src/**` edit), trivial typo.

**Run full routing** for: implement, build, add, wire, move, refactor under `src/**`.

---

## Step 1 — Frame

```markdown
**Task:** [one sentence]
**State:** [chat state]
**Feature:** [name or unknown]
**Touches:** server | client | shared | profile | remotes | vfx | ui | …
**Change type:** new file | move | wiring | bugfix
**Authority risk:** low | medium | high
```

---

## Step 2 — Resolve manifest

1. If user named a feature, search `Devlog/Feature/**` for `*-Manifest.md` or frontmatter `doc_type: manifest`.
2. Else match open/edited paths against manifest `src_roots` (longest prefix wins).
3. If no manifest: use **global state map** (Step 3) only; note `Manifest: none`.

Template: `Devlog/Guideline/Feature-Manifest-Template.md`

---

## Step 3 — Route skills

Read **`Devlog/Guideline/Guideline-Skills-Registry.md`** first (baseline, state→architecture, coding-practice triggers). **Registry wins** if this skill disagrees.

Merge **three lists** (dedupe):

### A — Architecture baseline (registry: Routing defaults)

- `@scope-layer-design`
- `@repo-folder-map`
- `@shared-vs-server-security`

### B — State map (registry: State → extra architecture; features/ from manifest or below)

| State | Add architecture | Add features/ |
|-------|------------------|---------------|
| `new-feature` | `feature-module-packing` | (from manifest or none) |
| `wiring` | `remote-networking` if remotes | (manifest) |
| `vfx` | — | `skill-effect-pipeline`, `vfx-broadcast`, `vfx-orchestrator-wiring` |
| `network` | `remote-networking` | — |
| `ui` | — | `roblox-hud-1080p`, `studio-scrape-to-ui` |
| `profile` | `data-service-profile`, `session-profile-source-of-truth` | — |
| `mocktest` | — | `mocktest-feature-mirror` |
| `animation` | — | (manifest `primary_doc` only) |
| `idea-only` | — | `@idea-refiner` — stop before impl |

### C — Manifest overrides

If manifest exists, **union** `skills.always` + `skills.<state>` from YAML. Manifest wins over generic state map for feature-specific `features/` skills.

### D — Coding-practice (registry: conditional)

| Trigger | Skill |
|---------|--------|
| `require(Packages.*)` | `package-docs` |
| review / ship-ready | `code-review` |
| spec / regression | `testez-spec` |
| logging in `src/**` | `sensitive-debug-triage` |
| doc sync request | `updatedoc` |
| exploit audit / security hardening | `exploit-checklist` |

When registry adds a skill, update registry via `@guideline-skills-sync` — do not edit this table alone.

### Route output (required before reads)

```markdown
## Feature routing
**State:** …
**Manifest:** [path or none]
**Architecture:** @…
**Features:** @…
**Coding-practice:** @…
**Skipped:** … — reason
**Devlog:** [manifest primary_doc + paths cited in chosen skills]
```

---

## Step 4 — Load

1. Read each listed `SKILL.md`.
2. Read manifest `primary_doc` when present.
3. Read Devlog paths cited in those skills (no blind vault scan).
4. Optional: `Devlog/Guideline/Data-Roles-And-Scope-Glossary.md` when scope terms are unclear.

**Gate:** no implementation edits until Step 4 completes (except urgent one-line typos).

---

## Step 5 — Plan

- Target `src/…` paths
- Authority owner
- Remotes yes/no
- Mocktest vs prod path

---

## Step 6 — Implement

Code; chase references per `repo-folder-map` and `structural-rename-refactor` rule.

---

## Invoke

- Auto on implementation under `src/**`.
- Manual: `@feature-routing` or `State: … | Feature: …` at session start.
