# Update-skills reference

## Feature-fit routing

Pick **one primary home** per lesson. Secondary cross-links are fine; do not duplicate full prose in two places.

| Lesson is about… | Primary home | Invoke / path | Secondary |
|------------------|--------------|---------------|-----------|
| Always-on constraint (security, cleanup, mocktest gates) | **Rule** | `.cursor/rules/*.mdc` | Link from skill if workflow-related |
| Repeatable **agent** workflow (how to build, review, place code) | **Skill** | `.cursor/skills/<category>/<name>/` | `reference.md` for detail |
| **Player-facing** behavior, design intent, module responsibilities | **Feature doc** | `Devlog/Kit/Feature/CoreLog/**` or manifest `primary_doc` | Run `@updatedoc` |
| **Routing** for future sessions (`src_roots`, which skills per state) | **Manifest note** | `Devlog/Kit/Feature/**/*-Manifest.md` | Update `@skill-orchestrator` examples if global |
| One bug, one file, env noise, rejected idea | **Defer** | Chat note only | — |

**Quick decision flow**

1. Would ignoring this hurt **every** future chat regardless of feature? → **rule**
2. Is it **how agents should work** on a repeatable task? → **skill**
3. Is it **what the game does** or **why we designed it this way**? → **feature doc**
4. Is it **where this feature lives** and **which skills to load**? → **manifest**
5. Otherwise → **defer**

**Pairing (common)**

| Pattern | Primary | Also |
|---------|---------|------|
| New folder layout + gameplay behavior | Skill (`repo-folder-map`, `feature-module-packing`) | Feature doc for behavior |
| Mocktest → prod promotion lesson | Skill (`mocktest-feature-mirror`) | Manifest `skills:` if new invoke habit |
| Security boundary mistake | Rule or extend `shared-vs-server-security` | Manifest if feature-specific roots wrong |

---

## Diagnosis prompts (root cause + success mechanics)

Run on Phase 1 output before Phase 2 routing.

### Root cause (repeat mistakes)

For each friction item, ask:

1. Did this happen **more than once** in the session or match a **known repo pattern**?
2. What is the **symptom** (wrong file, remote leak, blank UI, doc drift)?
3. What is the **root cause** — missing guardrail, skipped skill, ambiguous intent, wrong layer, no manifest?
4. Would a **skill** fix agent habit, a **rule** enforce always, a **manifest** fix routing, or **feature doc** fix design truth?

Only capture when **persistent = yes**. One-off Studio glitches → defer.

### Success mechanics (why it worked)

For each unblock, ask:

1. **What** was the decisive move (mocktest isolate, manifest match, Janitor cleanup, etc.)?
2. **Why** did it work (correct authority layer, existing skill already covered it, narrowed scope)?
3. Is it **portable** to future sessions?

If portable and an existing skill already covers 80% → **extend** that skill with the mechanic, do not fork.

---

## Bureaucracy structure (placement)

Use this table to prioritize **where** a lesson lands. Higher rows = stricter / more global. For feature-specific vs agent-specific split, see [Feature-fit routing](#feature-fit-routing) first.

| Tier | Location | Holds | Examples in this repo |
|------|----------|-------|------------------------|
| **P0 — Rules** | `.cursor/rules/*.mdc` | Always-on constraints | `janitor-cleanup`, `mocktest-temporary-workflow`, `tasknotes-access` |
| **P1 — Architecture** | `.cursor/skills/kit/architecture/` | Boundaries, folder map, networking, data | `repo-folder-map`, `feature-module-packing` |
| **P1 — Features** | `.cursor/skills/kit/features/` | Game systems, UI, VFX, mocktest mirror | `mocktest-feature-mirror`, `roblox-hud-1080p` |
| **P1 — Coding practice** | `.cursor/skills/kit/coding-practice/` | Packages, tests, review, doc sync | `package-docs`, `code-review`, `updatedoc` |
| **P2 — Devlog** | `.cursor/skills/Devlog/` | Obsidian vault syntax & plugins | `obsidian-markdown`, `json-canvas` |
| **P2 — Assistant** | `.cursor/skills/kit/assistant/` (`agent/`, `manual/`, `meta/`) | Pipeline, conversation modes, meta sync | `skill-orchestrator`, `roblox-orchestrator`, `idea-refiner`, `update-skills` |

**Priority guide**

- **P0** — Wrong placement causes security, data loss, or repo-wide harm → **rule**.
- **P1** — Repeatable workflow the team should invoke by name → **skill** in the matching category.
- **P2** — Supporting detail, examples, or narrow meta → skill `reference.md` section or defer.

---

## Sub-agent prompt (Phase 1)

Copy and adapt for `Task` (`subagent_type: explore`, `readonly: true`):

```text
You are extracting durable lessons from a development chat for a Roblox/Luau monorepo.

Return these sections only:

## Core intent
(one sentence)

## Intent sequence
(numbered list — order matters)

## Lessons learned
(bullets — what worked, failed, discovered conventions)

## Friction / mistakes
(bullets — include repeats; tag each with approximate count: once / 2+ / recurring)

## Reusable patterns
(checklists, placement rules, workflows worth a skill)

## Non-goals
(what must NOT become permanent guidance)

Do not propose file edits. Do not invent APIs. Stay grounded in the supplied conversation summary.
```

Parent agent then runs **Phase 1b** locally using [Diagnosis prompts](#diagnosis-prompts-root-cause--success-mechanics) — do not ask the sub-agent to pick skill vs feature doc; that is Phase 2.

---

## Sub-agent prompt (Phase 3 — project sync)

```text
Read `.cursor/skills/kit/README.md` and grep `.cursor/skills/**/SKILL.md` frontmatter descriptions.

For each lesson below, find the best existing skill or rule to extend, or recommend a new `category/skill-name`.

Lessons:
[paste from Phase 1 + Phase 1b diagnosis]

Return a table: Lesson | Best match (path or "none") | Category (if new) | Feature-fit (skill/rule/feature doc/manifest/defer) | Action (extend/create/rule/doc/manifest/defer) | Rationale (one line)

If Best match is "none" and the lesson is repeatable, Action must be **create** with a proposed `category/skill-name` unless Feature-fit is **feature doc** or **manifest**.
```

---

## Skill draft template

```markdown
---
name: skill-name
description: >-
  [Tags] One line WHAT. Use when … Keywords …. NOT for ….
disable-model-invocation: true
---

# Human title

## When to use
- …

## Workflow
1. …

## Output format
…

## Guardrails
- …

## Additional resources
- [reference.md](reference.md)
```

**Description rules:** third person; include trigger terms; state NOT scope to reduce overlap with sibling skills.

---

## Decision checklist (extend vs create vs feature-fit)

| Question | If yes → |
|----------|----------|
| Existing skill covers same triggers + domain? | **Extend** that skill |
| Lesson is one step inside a larger workflow? | Add section or `reference.md` to parent skill |
| No matching skill after grep + README scan? | **Create new skill** in correct category folder |
| Always-on constraint regardless of user intent? | **Rule** `.mdc` |
| Describes player behavior or design decisions? | **Feature doc** — `@updatedoc` |
| Affects `src_roots`, manifest `skills:`, or work state routing? | **Manifest note** |
| New domain fits an existing README category? | **Create** under that category; add README row |
| No README category fits (rare)? | Propose new category section in README + create skill |
| Tied to one bug / one file / one session? | **Defer** |
| Symptom without root cause? | **Defer** or one clarifying question |

**Default when unsure:** if the lesson would help again on a future chat → **create** skill (do not defer for lack of an existing file). If unsure between skill and feature doc → **feature doc** for *what*, **skill** for *how*.

---

## Category picker (where new skills go)

| Lesson is about… | Category | Example skills |
|------------------|----------|----------------|
| Where code lives, layers, remotes, profile/data boundaries | `architecture/` | `repo-folder-map`, `remote-networking` |
| Gameplay, UI, VFX, input, mocktest, balance | `features/` | `input-collision-check`, `roblox-hud-1080p` |
| Packages, tests, review, logging, doc sync habits | `coding-practice/` | `package-docs`, `code-review` |
| Obsidian syntax, canvases, bases, vault plugins | `Devlog/` | `obsidian-markdown`, `json-canvas` |
| Chat workflows, idea refinement, meta capture | `assistant/manual/`, `assistant/meta/` | `idea-refiner`, `update-skills` |

---

## New skill scaffold (create when missing)

```text
.cursor/skills/<category>/<skill-name>/
├── SKILL.md        # required — workflow + triggers
└── reference.md    # optional — tables, grep patterns, examples
```

Then in `.cursor/skills/kit/README.md`, under the matching `## Category` table:

```markdown
| `skill-name` | `category/skill-name/SKILL.md` |
```

And in `.cursor/skills/kit/_route/<category>.yaml`, add a Tier-1 row (pick index — not the skill body):

```yaml
  - name: skill-name
    body: category/skill-name/SKILL.md
    role: conditional   # baseline | state | conditional | catalog | meta
    states: []
    keywords: [trigger phrases]
    path_globs: []
    never_with: []
```

See `.cursor/skills/kit/_route/SCHEMA.md`. Finish with `@guideline-skills-sync` + verify script.

---

## README row template

Add under the correct category in `.cursor/skills/kit/README.md`:

```markdown
| `skill-name` | `category/skill-name/SKILL.md` |
```

## Route row template

Add under the matching shard in `.cursor/skills/kit/_route/`:

```yaml
  - name: skill-name
    body: category/skill-name/SKILL.md
    role: conditional
    states: []
    keywords: []
    path_globs: []
    never_with: []
```
