---
name: skill-orchestrator
description: >-
  [Assistant][Skill picker] Selects which project skills to activate for the current ask — architecture,
  coding-practice, features/, assistant/manual, Devlog. Always-on thin rule (.cursor/rules/kit/skill-orchestrator.mdc)
  triages every turn; full skill loads on pick / pick-and-load. Reads Tier-1 route shards under .cursor/skills/kit/_route/,
  Guideline-Skills-Registry (architecture authority), feature manifests; emits must/optional/skip pack, then loads
  only those SKILL.md bodies. Use when starting implementation under src/**, when the user asks which skills apply,
  what to @-invoke, pick skills, route skills, or before @roblox-orchestrator Phase 1. Keywords: skill pack,
  relevant skills, activate skill, manifest, chat state, routing. NOT the
  engineering manager (@roblox-orchestrator, on-demand only) and NOT an implementer — pick and load only.
---

# Skill Orchestrator (skill picker)

**Job:** decide which skills in **this project** are relevant for the ask, say why, and load them.

**Not this skill:** engineering management / worker delegation → `@roblox-orchestrator`. Writing `src/**` → after the pack is loaded (normal chat or workers). Experience design → `@expdesign` (may be *in* the pack).

**Token rule:** pick from **Tier-1 route shards** only. Never scan every `SKILL.md` to discover candidates. Never use README as the pick hot path (human catalog only).

---

## When to run

| Trigger | Action |
|---------|--------|
| User asks "which skills?", "what should I @?", "pick skills" | **Pick-only** — emit skill pack; stop |
| About to edit `src/**` (non-typo) | **Pick → Load** — then implement (or hand to `@roblox-orchestrator`) |
| `@roblox-orchestrator` Phase 1 | **Pick → Load** — pack feeds the Orchestrator spec **Routing** line |
| Quiz / explain-only / idea-only with no code | Skip unless user explicitly asks for a skill pack |

---

## Sources of truth (read in order)

1. **Tier-1 route shards** — `.cursor/skills/kit/_route/*.yaml` (+ `SCHEMA.md` if unfamiliar). Open **only matching shards** (see SCHEMA). Facet intersect → candidate **names**.
2. **`Devlog/Kit/Guideline/Guideline-Skills-Registry.md`** — architecture / coding-practice **authority** when a route role disagrees with the registry. Prefer fixing the shard; do not invent names.
3. **Feature manifest** — `Devlog/Kit/Feature/**/*-Manifest.md` (`src_roots`, `skills.always`, `skills.<state>`, `primary_doc`).
4. **Task text + open paths** — infer chat **state** and keywords for facet hits.
5. **Catalog README** — `.cursor/skills/kit/README.md` — **human inventory only**; open only if a name is missing from shards (then sync via `@guideline-skills-sync`).

Do not invent skill names. Every `@name` must exist in a route shard (and on disk as `body`).

---

## Chat states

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
| `animation` | Animation assets / tracks (manifest / Devlog; few dedicated skills) |
| `idea-only` | Refine scope — prefer `@idea-refiner`; no impl pack |

If state is missing, infer from the Frame; ask one clarifying line only when ambiguous.

---

## Pipeline

### Step 0 — Triage

- **Skip:** trivial typo, pure quiz/explain (unless user wants a pack).
- **Pick-only:** skill-discovery asks.
- **Pick → Load:** any non-trivial `src/**` work or orchestrator Phase 1.

### Step 1 — Frame

```markdown
**Task:** [one sentence]
**State:** [chat state]
**Feature:** [name or unknown]
**Touches:** server | client | shared | profile | remotes | vfx | ui | …
**Change type:** new file | move | wiring | bugfix | design-only | skill-discovery
**Authority risk:** low | medium | high
**Mode:** pick-only | pick-and-load
**Route shards:** [list 1–3 yaml files you will open]
```

### Step 2 — Resolve manifest

1. Named feature → search `Devlog/Kit/Feature/**` for `*-Manifest.md` / `doc_type: manifest`.
2. Else match paths against manifest `src_roots` (longest prefix wins).
3. No manifest → route shards + registry only; note `Manifest: none`.

Template: `Devlog/Kit/Guideline/Feature-Manifest-Template.md`

### Step 3 — Build skill pack (facet pick)

Merge and **dedupe**. Prefer **fewer** skills with clear reasons over dumping the catalog.

#### A — Open route shards (Tier-1)

Using Frame `Touches` / state, open **only**:

| Shape | Shards |
|-------|--------|
| `src/**` / network / profile / security | `architecture.yaml` (+ `coding-practice.yaml` if packages/tests/logs) |
| ui / vfx / mocktest / balance / assets | `features.yaml` |
| vault / canvas / bases / URL | `devlog.yaml` |
| orchestrate / idea / quiz / skill meta | `assistant.yaml` |

Read `SCHEMA.md` once if the shard format is unfamiliar. **Do not** open all five shards unless the ask truly spans them.

#### B — Facet intersect → candidates

From opened shards, collect `name` where **any** of:

- `role: baseline` and task edits `src/**`
- `states` contains Frame state
- any `keywords` token appears in the task (case-insensitive)
- any `path_globs` matches open/touched paths
- manifest lists the skill

Respect `never_with` when both would be Must (keep the more specific).

#### C — Manifest overrides

Union `skills.always` + `skills.<state>`. Manifest **wins** for feature-specific `features/` skills.

#### D — Registry check (architecture / coding-practice only)

If a candidate is architecture/coding-practice and the registry routing role differs from the shard, **prefer registry** and note the drift (fix via `@guideline-skills-sync` when that is in scope).

#### E — Cap and classify

- Prefer ≤ **8** Must-activate skills unless authority risk is high.
- Optional ≤ **3** unless user asked for a broad pack.
- Skip tempting-but-wrong skills explicitly.

Common pipeline names (still must appear in `assistant.yaml` to activate):

| Trigger | Skill | Role in pack |
|---------|--------|--------------|
| Feature-sized build, "orchestrate", multi-file system | `@roblox-orchestrator` | **Pipeline next** |
| Feel / thrill / player brag before build | `@expdesign` | Optional or must before manager |
| Placement / block ownership before code | `@blockmap` | Optional |
| Idea worth / scope only | `@idea-refiner` | Must for idea-only; stop |
| Tradeoff discussion | `@idea-tradeoff` | Optional |
| After adding/renaming any project skill | `@guideline-skills-sync` | Meta — route (+ registry if guideline) |

When registry or route rows change, sync via `@guideline-skills-sync` — do not invent rows only in this skill.

### Step 4 — Emit skill pack (required)

```markdown
## Skill pack
**Task:** …
**State:** …
**Manifest:** [path or none]
**Route shards:** [files opened]
**Mode:** pick-only | pick-and-load

### Must activate
| Skill | Why |
|-------|-----|
| @… | … |

### Optional
| Skill | Why (activate if …) |
|-------|---------------------|
| @… | … |

### Skip
| Skill | Why not |
|-------|---------|
| @… | … |

**Devlog to read:** [manifest primary_doc + paths cited by must skills]
**Pipeline next:** stop | implement-in-chat | @roblox-orchestrator | @expdesign | @idea-refiner
```

Rules for the pack:

- Every **Must** skill gets a one-line **why** tied to this task (not "baseline" alone — say what risk it covers).
- **Skip** is as valuable as **Must** — name tempting-but-wrong skills when the ask would confuse them (e.g. skip `@roblox-orchestrator` on a one-line fix).
- Prefer ≤ 8 must-activate skills unless authority risk is high.
- Never list a skill you will not read in Step 5 (pick-and-load).

### Step 5 — Load (pick-and-load only)

1. Read each **Must activate** `SKILL.md` via route `body` (and Optional only if you chose to activate them).
2. Read manifest `primary_doc` when present.
3. Read Devlog paths cited by those skills (no blind vault scan).
4. Optional glossary: `Devlog/Kit/Guideline/Data-Roles-And-Scope-Glossary.md` when scope terms are unclear.

**Gate:** no `src/**` implementation edits until Step 5 completes (except urgent one-line typos).

### Step 6 — Hand off (not implement here)

| Pipeline next | What you do |
|---------------|-------------|
| `stop` | Pack was the deliverable |
| `implement-in-chat` | Proceed with normal coding using loaded skills |
| `@roblox-orchestrator` | Paste pack summary into Phase 1 **Routing**; do not start workers until user `go` |
| `@expdesign` / `@idea-refiner` | Invoke that skill; do not code yet |

This skill **does not** write production Luau and **does not** spawn `luau-implementer`.

---

## Invoke

- **Always-on gate:** `.cursor/rules/kit/skill-orchestrator.mdc` (`alwaysApply: true`) — thin triage every turn; full skill read only when triage says pick / pick-and-load.
- Manual: `@skill-orchestrator`, "pick skills", "which skills apply?", or `State: … | Feature: …`.
- **Not always-on:** `@roblox-orchestrator` stays on-demand (feature-sized / user `orchestrate`).

---

## Relationship map

```text
ask → @skill-orchestrator (this)
        → open 1–3 _route/*.yaml (Tier-1)
        → skill pack
        → load listed SKILL.md only (Tier-2)
        ├─→ implement-in-chat
        ├─→ @roblox-orchestrator → go → luau-* workers
        └─→ @expdesign / @blockmap / @idea-refiner (when pack says so)

skill create/rename → @guideline-skills-sync → update _route + registry/README as needed
```
