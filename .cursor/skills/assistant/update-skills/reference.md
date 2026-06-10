# Update-skills reference

## Bureaucracy structure (placement)

Use this table to prioritize **where** a lesson lands. Higher rows = stricter / more global.

| Tier | Location | Holds | Examples in this repo |
|------|----------|-------|------------------------|
| **P0 — Rules** | `.cursor/rules/*.mdc` | Always-on constraints | `janitor-cleanup`, `mocktest-temporary-workflow`, `tasknotes-access` |
| **P1 — Architecture** | `.cursor/skills/architecture/` | Boundaries, folder map, networking, data | `repo-folder-map`, `feature-module-packing` |
| **P1 — Features** | `.cursor/skills/features/` | Game systems, UI, VFX, mocktest mirror | `mocktest-feature-mirror`, `roblox-hud-1080p` |
| **P1 — Coding practice** | `.cursor/skills/coding-practice/` | Packages, tests, review, doc sync | `package-docs`, `code-review`, `updatedoc` |
| **P2 — Devlog** | `.cursor/skills/devlog/` | Obsidian vault syntax & plugins | `obsidian-markdown`, `json-canvas` |
| **P2 — Assistant** | `.cursor/skills/assistant/` | Conversation modes, meta workflows | `idea-refiner`, `update-skills` |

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

## Reusable patterns
(checklists, placement rules, workflows worth a skill)

## Non-goals
(what must NOT become permanent guidance)

Do not propose file edits. Do not invent APIs. Stay grounded in the supplied conversation summary.
```

---

## Sub-agent prompt (Phase 3 — project sync)

```text
Read `.cursor/skills/README.md` and grep `.cursor/skills/**/SKILL.md` frontmatter descriptions.

For each lesson below, find the best existing skill or rule to extend, or recommend a new `category/skill-name`.

Lessons:
[paste from Phase 1]

Return a table: Lesson | Best match (path or "none") | Category (if new) | Action (extend/create/rule/defer) | Rationale (one line)

If Best match is "none" and the lesson is repeatable, Action must be **create** with a proposed `category/skill-name`.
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

## Decision checklist (extend vs create)

| Question | If yes → |
|----------|----------|
| Existing skill covers same triggers + domain? | **Extend** that skill |
| Lesson is one step inside a larger workflow? | Add section or `reference.md` to parent skill |
| No matching skill after grep + README scan? | **Create new skill** in correct category folder |
| Always-on constraint regardless of user intent? | **Rule** `.mdc` |
| New domain fits an existing README category? | **Create** under that category; add README row |
| No README category fits (rare)? | Propose new category section in README + create skill |
| Tied to one bug / one file / one session? | **Defer** |

**Default when unsure:** if the lesson would help again on a future chat → **create** (do not defer for lack of an existing file).

---

## Category picker (where new skills go)

| Lesson is about… | Category | Example skills |
|------------------|----------|----------------|
| Where code lives, layers, remotes, profile/data boundaries | `architecture/` | `repo-folder-map`, `remote-networking` |
| Gameplay, UI, VFX, input, mocktest, balance | `features/` | `input-collision-check`, `roblox-hud-1080p` |
| Packages, tests, review, logging, doc sync habits | `coding-practice/` | `package-docs`, `code-review` |
| Obsidian syntax, canvases, bases, vault plugins | `devlog/` | `obsidian-markdown`, `json-canvas` |
| Chat workflows, idea refinement, meta capture | `assistant/` | `idea-refiner`, `update-skills` |

---

## New skill scaffold (create when missing)

```text
.cursor/skills/<category>/<skill-name>/
├── SKILL.md        # required — workflow + triggers
└── reference.md    # optional — tables, grep patterns, examples
```

Then in `.cursor/skills/README.md`, under the matching `## Category` table:

```markdown
| `skill-name` | `category/skill-name/SKILL.md` |
```

---

## README row template

Add under the correct category in `.cursor/skills/README.md`:

```markdown
| `skill-name` | `category/skill-name/SKILL.md` |
```
