---
name: update-skills
description: >-
  [Assistant][Meta] End-of-session distill — summarize core intent, root causes of repeat mistakes, why
  approaches worked, route each lesson to the right home (skill, rule, feature doc, manifest note, or
  defer), sync with existing assets, then extend or create skills/rules. Use when the user says update
  skill, update skills, distill this chat, capture lessons learned, turn this into a skill, or
  @update-skills. May recommend @updatedoc for feature design prose; does not ship Luau without an
  explicit code request.
disable-model-invocation: true
---

# Update skills (chat → project knowledge)

Turn **this conversation’s** context and experience into durable project guidance: **skills** (`.cursor/skills/`), **rules** (`.cursor/rules/`), and — when the lesson is feature-specific — a routed handoff to **feature docs** or **manifest notes** (`Devlog/Kit/Feature/**`).

## Strict invocation gate

- **Follow this skill only** when the user clearly requests it: **`update skill`**, **`update skills`**, **`@update-skills`**, **“distill this chat”**, **“capture lessons learned”**, **“turn this into a skill”**, or equivalent.
- If this file is in context but the user did **not** ask for skill/rule work, **ignore** it.

## Core rule: update or create

For every durable lesson from the chat:

1. **Search** `.cursor/skills/` and `.cursor/rules/` for an existing home.
2. **If a skill exists and fits** → **extend** it (`SKILL.md`, `reference.md` as needed).
3. **If no skill exists** → **create a new skill** — categorize it, place it in the correct folder, register it in the README **and** Tier-1 `_route` shard. Do not leave a repeatable lesson as chat-only.
4. **If always-on guardrail** → new or updated **rule** (`.cursor/rules/*.mdc`).
5. **Defer** only for one-offs, stale experiments, or lessons the user rejects.

**Extend when there is a match; create when there is not.** Skills teach *how*; rules enforce *always*.

## Outcomes (pick one per lesson)

Use [reference.md — Feature-fit routing](reference.md#feature-fit-routing) when unsure.

| Outcome | When | Target |
|---------|------|--------|
| **Extend existing skill** | Matching `name` / domain / trigger in same category | Edit that skill’s `SKILL.md` (+ `reference.md` if needed) |
| **Create new skill** | Repeatable workflow or domain pattern; **no adequate existing skill** | New `category/skill-name/` + `SKILL.md` (+ `reference.md` if needed) + README row + `_route/<category>.yaml` row |
| **New or update rule** | Always-on guardrail, not a named workflow | `.cursor/rules/*.mdc` |
| **Feature doc handoff** | Lesson is **feature behavior/design** — how the game works, not how agents work | Recommend or run **`@updatedoc`** on `Devlog/Kit/Feature/CoreLog/**` or feature `primary_doc` |
| **Manifest note** | Lesson affects **routing** — `src_roots`, `skills:` list, `work_states`, invoke habits | Edit `Devlog/Kit/Feature/**/*-Manifest.md` or propose new manifest from template |
| **Defer** | One-off fix, too narrow, experimental, or user declined | Note in chat only — do not write files |

---

## Pipeline (run in order)

Copy and track:

```
Update-skills progress:
- [ ] Phase 1 — Extract (sub-agent)
- [ ] Phase 1b — Diagnose (root cause + success mechanics)
- [ ] Phase 2 — Categorize & feature-fit route
- [ ] Phase 3 — Project sync
- [ ] Phase 4 — Fit summary + user checkpoint
- [ ] Phase 5 — Refine & write
```

### Phase 1 — Extract (sub-agent)

Launch **`Task`** with `subagent_type: explore` (readonly) on **this chat’s** thread. Use the prompt in [reference.md — Phase 1](reference.md#sub-agent-prompt-phase-1). Return **only** structured sections:

1. **Core intent** — one sentence: what the user was really trying to achieve.
2. **Intent sequence** — ordered list of sub-intents as they appeared or depended on each other.
3. **Lessons learned** — what worked, what failed, surprises, conventions discovered.
4. **Reusable patterns** — steps, checklists, placement rules, anti-patterns worth preserving.
5. **Non-goals** — what should *not* become a skill (one-offs, stale experiments).

If the chat is long, the parent agent may summarize first, then pass that summary to the sub-agent.

### Phase 1b — Diagnose (root cause + success mechanics)

On Phase 1 output, run [reference.md — Diagnosis prompts](reference.md#diagnosis-prompts-root-cause--success-mechanics):

**Root causes** — for each mistake or friction that appeared **twice or more**, or that blocked progress:

- **Symptom** — what went wrong (observable).
- **Root cause** — why it kept happening (missing rule, wrong folder, unclear intent, skipped skill, etc.).
- **Persistent?** — `yes` only if likely to recur without a capture; `no` for one-off environment noise.

Gate: do **not** write a skill/rule from a symptom alone — capture the root cause or defer.

**Success mechanics** — for each approach that **unblocked** the session:

- **What worked** — the move or pattern.
- **Why it worked** — the underlying reason (correct layer, manifest match, mocktest isolation, etc.).
- **Portable?** — should this become guidance (`yes` / `no`).

Prefer extending an existing skill when the success mechanic is a slice of an established workflow.

### Phase 2 — Categorize & feature-fit route

Read [reference.md](reference.md) for the placement table and [feature-fit routing](reference.md#feature-fit-routing). For **each** reusable pattern (from Phase 1 + 1b), assign:

1. **Category** (required for new skills) — pick exactly one:
   - `architecture` — boundaries, folder map, networking, data, security placement
   - `features` — game systems, UI, VFX, input, mocktest mirror, balance
   - `coding-practice` — packages, tests, review, logging, doc sync
   - `devlog` — Obsidian vault syntax, canvases, bases, Devlog plugins
   - `assistant` — conversation modes, meta workflows (like this skill)
2. **Skill name** — kebab-case, specific, not `helper` / `utils` (e.g. `input-collision-check`)
3. **Folder path** — `.cursor/skills/<category>/<skill-name>/SKILL.md`
4. **Priority** — `P0` → rule; `P1` → skill; `P2` → `reference.md` section or sibling skill
5. **Artifact type** — extend existing skill | **new skill** | rule | **feature doc** | **manifest note** | defer
6. **Feature** — manifest `feature_id` or `src_roots` match if lesson is feature-scoped; else `global`

**Rules vs skills vs feature docs:** boundary violations, cleanup mandates, doc access limits → **rule**. Repeatable agent/workflow habit → **skill**. Player-facing behavior, design decisions, module responsibilities → **feature doc** (`@updatedoc`). Routing index (`skills:`, `src_roots`, `work_states`) → **manifest note**. See feature-fit table in reference.

If the lesson spans two domains, pick the **primary** category and cross-link the related skill in the body.

### Phase 3 — Project sync (sub-agent optional)

Before writing anything:

1. Read `.cursor/skills/kit/README.md` — inventory and category sections.
2. **Grep / read** candidate existing skills (frontmatter `name` + description).
3. Read `.cursor/rules/*.mdc` for overlap.
4. For each lesson, decide: **extend existing** | **create new skill** | **new/update rule** | **feature doc** | **manifest note** | **defer**.

| Sync result | Action |
|-------------|--------|
| Strong match to existing skill | **Extend** — do not create a duplicate |
| Partial overlap | **Extend** parent skill; add cross-link, not a fork |
| No match, repeatable lesson | **Create new skill** in the Phase 2 category folder |
| No match, always-on constraint | **Create or update rule** |
| Feature behavior / design truth | **`@updatedoc`** handoff or write with approval |
| Routing / `src_roots` / manifest `skills:` | **Manifest note** |

Do not duplicate `mocktest-feature-mirror`, `package-docs`, `updatedoc`, etc. — **extend** when the lesson is a slice of that domain. **Create** when the domain is new or distinct enough for its own `@skill-name`.

### Phase 4 — Fit summary + checkpoint

Present to the user **before** editing files (unless they said “just do it”):

```markdown
## Update-skills fit summary

**Core intent:** …

**Intent sequence:**
1. …
2. …

**Root causes (persistent only):**

| Symptom | Root cause | Capture? |
|---------|------------|----------|
| … | … | yes / defer |

**Success mechanics (portable only):**

| What worked | Why | Capture? |
|-------------|-----|----------|
| … | … | yes / defer |

**Proposed captures:**

| Priority | Lesson | Feature | Fit home | Path / invoke | Action |
|----------|--------|---------|----------|---------------|--------|
| P0/P1/P2 | … | battle / global | skill / rule / feature doc / manifest | `@skill-name`, `@updatedoc`, manifest path | extend / **create** / rule / doc / manifest / defer |

**New skills to create:** (list `category/skill-name` for each)

**Feature doc handoffs:** (list paths + what to sync — run `@updatedoc` in same session if user approves)

**Manifest notes:** (list manifest paths + what to add to `skills:` or `src_roots`)

**Deferred (not writing):** …

**Ready to write?** (default: wait for confirmation)
```

If multiple captures, process **highest priority first** (P0 → P1 → P2).

### Phase 5 — Refine & write

Only after fit summary is accepted (or user waived review):

**When extending an existing skill**

1. Edit `SKILL.md` (+ `reference.md` if detail grew).
2. Preserve existing structure and triggers; append or refine sections — do not bloat unrelated areas.

**When creating a new skill** (no existing match)

1. Create folder: `.cursor/skills/<category>/<skill-name>/`
2. Write `SKILL.md` from [reference.md](reference.md) template.
3. Add `reference.md` when the skill needs grep tables, placement maps, or examples (keep `SKILL.md` under ~500 lines).
4. **Register in README** — add a row under the **correct category table** in `.cursor/skills/kit/README.md` (alphabetical within section is fine).
5. **Register in Tier-1 route** — add/update row in `.cursor/skills/kit/_route/<category>.yaml` (`name`, `body`, `role`, `states`, `keywords`, `path_globs`) per `_route/SCHEMA.md`.
6. **Do not** create skills at the skills root — always under a category subfolder.

**Both paths**

1. **Frontmatter:** `name` (kebab-case), third-person `description` with WHAT + WHEN + NOT.
2. Set `disable-model-invocation: true` unless the lesson must auto-apply from ambient context.
3. **Cross-link** related skills/rules in the body (one level deep).
4. Re-read the draft against Phase 1 lessons — remove chat-specific noise, keep portable steps.
5. **Always** run **`@guideline-skills-sync`** before finishing (route shard for every category; registry + README verify when `architecture` / `coding-practice`; verify script).

**When artifact type is feature doc**

1. Do **not** silently rewrite Devlog — user must approve in Phase 4 (or said “just do it”).
2. Run **`@updatedoc`** for the scoped feature, grounded in Phase 1b success mechanics and agreed behavior.
3. Mention paired skill captures in the doc only when they affect feature behavior or placement.

**When artifact type is manifest note**

1. Resolve manifest via `Devlog/Kit/Feature/**/*-Manifest.md` or `Devlog/Kit/Guideline/Feature-Manifest-Template.md`.
2. Update only routing fields (`src_roots`, `skills`, `work_states`, `primary_doc`) — not full design prose.
3. If no manifest exists but `src_roots` are stable, propose creating one in the fit summary.

**Do not** write to `~/.cursor/skills-cursor/` (Cursor-managed). Prefer **project** `.cursor/skills/` unless the user asks for personal scope.

---

## Output (after write)

Short summary:

- Which files **created** vs **updated** and **why**
- Category + path for each new skill (e.g. `features/input-collision-check/`)
- Invoke hint: `@skill-name` or rule name
- Feature doc / manifest updates (or pending `@updatedoc` handoff)
- Root causes addressed vs deferred
- What was **deferred** and why

---

## Guardrails

- One conversation may yield **zero** captures — say so explicitly.
- Do not turn transient debugging or mocktest prototypes into permanent skills without user confirmation.
- Do not edit `Devlog/Product/TaskNotes/**` unless the user explicitly asked for task work.
- **Root-cause gate:** recurring symptom without identified root cause → defer or ask one clarifying line; do not invent shallow labels.
- **Feature-fit gate:** player/design truth → feature doc; agent workflow → skill; always-on constraint → rule; routing index → manifest — do not dump everything into one skill.
- Start the **next** implementation session with **`@skill-orchestrator`** when manifest or `src_roots` changed.

## Additional resources

- Placement table and skill template: [reference.md](reference.md)
- Skill index (human): `.cursor/skills/kit/README.md`
- Tier-1 pick map: `.cursor/skills/kit/_route/` (`SCHEMA.md` + shards)
- Authoring conventions: `~/.cursor/skills-cursor/create-skill/SKILL.md` (structure only; do not write there)
