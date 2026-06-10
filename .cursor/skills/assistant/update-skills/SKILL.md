---
name: update-skills
description: >-
  [Assistant][Meta] Distills lessons from the current chat into project skills or rules — summarize core
  intent, sequence intents, categorize and place each capture in the correct skills/rules folder, sync
  with existing assets, then update an existing skill or create a new one when none fits. Use when the
  user says update skill, update skills, distill this chat, capture lessons learned, turn this into a
  skill, or @update-skills. NOT for feature docs (@updatedoc) or shipping Luau without an explicit
  skill/rule write request.
disable-model-invocation: true
---

# Update skills (chat → project knowledge)

Turn **this conversation’s** context and experience into durable project guidance: a new or updated **skill** (`.cursor/skills/`) or, when appropriate, a **rule** (`.cursor/rules/`).

## Strict invocation gate

- **Follow this skill only** when the user clearly requests it: **`update skill`**, **`update skills`**, **`@update-skills`**, **“distill this chat”**, **“capture lessons learned”**, **“turn this into a skill”**, or equivalent.
- If this file is in context but the user did **not** ask for skill/rule work, **ignore** it.

## Core rule: update or create

For every durable lesson from the chat:

1. **Search** `.cursor/skills/` and `.cursor/rules/` for an existing home.
2. **If a skill exists and fits** → **extend** it (`SKILL.md`, `reference.md` as needed).
3. **If no skill exists** → **create a new skill** — categorize it, place it in the correct folder, register it in the README. Do not leave a repeatable lesson as chat-only.
4. **If always-on guardrail** → new or updated **rule** (`.cursor/rules/*.mdc`).
5. **Defer** only for one-offs, stale experiments, or lessons the user rejects.

**Extend when there is a match; create when there is not.** Skills teach *how*; rules enforce *always*.

## Outcomes (pick one per lesson)

| Outcome | When | Target |
|---------|------|--------|
| **Extend existing skill** | Matching `name` / domain / trigger in same category | Edit that skill’s `SKILL.md` (+ `reference.md` if needed) |
| **Create new skill** | Repeatable workflow or domain pattern; **no adequate existing skill** | New `category/skill-name/` + `SKILL.md` (+ `reference.md` if needed) + README row |
| **New or update rule** | Always-on guardrail, not a named workflow | `.cursor/rules/*.mdc` |
| **Defer** | One-off fix, too narrow, experimental, or user declined | Note in chat only — do not write files |

---

## Pipeline (run in order)

Copy and track:

```
Update-skills progress:
- [ ] Phase 1 — Extract (sub-agent)
- [ ] Phase 2 — Bureaucracy map
- [ ] Phase 3 — Project sync
- [ ] Phase 4 — Fit summary + user checkpoint
- [ ] Phase 5 — Refine & write
```

### Phase 1 — Extract (sub-agent)

Launch **`Task`** with `subagent_type: explore` (readonly) on **this chat’s** thread. Prompt it to return **only** structured JSON-like sections (markdown is fine):

1. **Core intent** — one sentence: what the user was really trying to achieve.
2. **Intent sequence** — ordered list of sub-intents as they appeared or depended on each other.
3. **Lessons learned** — what worked, what failed, surprises, conventions discovered.
4. **Reusable patterns** — steps, checklists, placement rules, anti-patterns worth preserving.
5. **Non-goals** — what should *not* become a skill (one-offs, stale experiments).

If the chat is long, the parent agent may summarize first, then pass that summary to the sub-agent.

### Phase 2 — Categorize & place

Read [reference.md](reference.md) for the placement table. For **each** reusable pattern, assign:

1. **Category** (required for new skills) — pick exactly one:
   - `architecture` — boundaries, folder map, networking, data, security placement
   - `features` — game systems, UI, VFX, input, mocktest mirror, balance
   - `coding-practice` — packages, tests, review, logging, doc sync
   - `devlog` — Obsidian vault syntax, canvases, bases, Devlog plugins
   - `assistant` — conversation modes, meta workflows (like this skill)
2. **Skill name** — kebab-case, specific, not `helper` / `utils` (e.g. `input-collision-check`)
3. **Folder path** — `.cursor/skills/<category>/<skill-name>/SKILL.md`
4. **Priority** — `P0` → rule; `P1` → skill; `P2` → `reference.md` section or sibling skill
5. **Artifact type** — extend existing skill | **new skill** | rule | defer

**Rules vs skills:** boundary violations, cleanup mandates, doc access limits → **rule**. Repeatable feature or tooling workflow → **skill** (create if missing).

If the lesson spans two domains, pick the **primary** category and cross-link the related skill in the body.

### Phase 3 — Project sync (sub-agent optional)

Before writing anything:

1. Read `.cursor/skills/README.md` — inventory and category sections.
2. **Grep / read** candidate existing skills (frontmatter `name` + description).
3. Read `.cursor/rules/*.mdc` for overlap.
4. For each lesson, decide: **extend existing** | **create new skill** | **new/update rule** | **defer**.

| Sync result | Action |
|-------------|--------|
| Strong match to existing skill | **Extend** — do not create a duplicate |
| Partial overlap | **Extend** parent skill; add cross-link, not a fork |
| No match, repeatable lesson | **Create new skill** in the Phase 2 category folder |
| No match, always-on constraint | **Create or update rule** |

Do not duplicate `mocktest-feature-mirror`, `package-docs`, `updatedoc`, etc. — **extend** when the lesson is a slice of that domain. **Create** when the domain is new or distinct enough for its own `@skill-name`.

### Phase 4 — Fit summary + checkpoint

Present to the user **before** editing files (unless they said “just do it”):

```markdown
## Update-skills fit summary

**Core intent:** …

**Intent sequence:**
1. …
2. …

**Proposed captures:**

| Priority | Lesson | Category | Path / invoke | Action |
|----------|--------|----------|---------------|--------|
| P0/P1/P2 | … | architecture / features / … | `@skill-name` or `rule-name` | extend / **create** / rule / defer |

**New skills to create:** (list `category/skill-name` for each)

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
4. **Register in README** — add a row under the **correct category table** in `.cursor/skills/README.md` (alphabetical within section is fine).
5. **Do not** create skills at the skills root — always under a category subfolder.

**Both paths**

1. **Frontmatter:** `name` (kebab-case), third-person `description` with WHAT + WHEN + NOT.
2. Set `disable-model-invocation: true` unless the lesson must auto-apply from ambient context.
3. **Cross-link** related skills/rules in the body (one level deep).
4. Re-read the draft against Phase 1 lessons — remove chat-specific noise, keep portable steps.

**Do not** write to `~/.cursor/skills-cursor/` (Cursor-managed). Prefer **project** `.cursor/skills/` unless the user asks for personal scope.

---

## Output (after write)

Short summary:

- Which files **created** vs **updated** and **why**
- Category + path for each new skill (e.g. `features/input-collision-check/`)
- Invoke hint: `@skill-name` or rule name
- What was **deferred** and why

---

## Guardrails

- One conversation may yield **zero** captures — say so explicitly.
- Do not turn transient debugging or mocktest prototypes into permanent skills without user confirmation.
- Do not edit `Devlog/TaskNotes/**` unless the user explicitly asked for task work.
- Pair with `@updatedoc` when the lesson also belongs in feature docs — skills and Devlog serve different audiences.

## Additional resources

- Placement table and skill template: [reference.md](reference.md)
- Skill index: `.cursor/skills/README.md`
- Authoring conventions: `~/.cursor/skills-cursor/create-skill/SKILL.md` (structure only; do not write there)
