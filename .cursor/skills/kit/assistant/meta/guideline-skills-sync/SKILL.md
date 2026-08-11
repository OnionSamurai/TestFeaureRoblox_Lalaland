---
name: guideline-skills-sync
description: >-
  [Assistant][Meta] Keeps project skills discoverable: updates Tier-1 route shards under .cursor/skills/kit/_route/
  for any category; for architecture/ and coding-practice/ also syncs Guideline-Skills-Registry, README,
  skill-orchestrator pointers, manifest template, and cross-links. Use when adding, renaming, or materially
  updating any SKILL.md under .cursor/skills/; after @update-skills creates skills; keywords sync registry,
  skills route map, new architecture skill, guideline skills. NOT for typo-only edits with no name/routing change.
disable-model-invocation: true
---

# Guideline skills sync (skills → maps)

Run when a project skill is **created, renamed, or materially updated** (triggers, routing role, keywords — NOT typo-only).

**Two sync scopes:**

| Scope | When | Targets |
|-------|------|---------|
| **Route (all categories)** | Any `.cursor/skills/**/SKILL.md` change | Matching `.cursor/skills/kit/_route/<category>.yaml` row + verify |
| **Registry (guideline only)** | `architecture/` or `coding-practice/` | `Guideline-Skills-Registry.md` + README + orchestrator if role changed |

**Source of truth for pick index:** `.cursor/skills/kit/_route/` (+ `SCHEMA.md`).  
**Source of truth for architecture/coding-practice roles:** `Devlog/Kit/Guideline/Guideline-Skills-Registry.md` (registry wins on conflict — fix the shard).

---

## Pipeline (do not skip steps)

```
Guideline-skills sync:
- [ ] 1 — Inventory change
- [ ] 2 — Route shard (always)
- [ ] 3 — Registry (architecture / coding-practice only)
- [ ] 4 — README
- [ ] 5 — skill-orchestrator (if pick protocol / role map changed)
- [ ] 6 — Manifest template + feature manifests
- [ ] 7 — Cross-links
- [ ] 8 — Verify script
```

### 1 — Inventory change

Read the changed `SKILL.md` frontmatter: `name`, `description`, routing implications. Note category folder (`architecture`, `features`, `coding-practice`, `devlog`, `assistant`).

### 2 — Route shard (always — every category)

Edit the matching file under `.cursor/skills/kit/_route/`:

| Category folder | Shard |
|-----------------|-------|
| `architecture/` | `architecture.yaml` |
| `coding-practice/` | `coding-practice.yaml` |
| `features/` | `features.yaml` |
| `devlog/` | `devlog.yaml` |
| `assistant/` (agent, manual, meta) | `assistant.yaml` |

For each skill:

- **Create** — add a row: `name`, `body`, `role`, `states`, `keywords`, `path_globs`, `never_with` (see `_route/SCHEMA.md`)
- **Rename** — change `name` + `body`; grep other shards / manifests / README for the old name
- **Material update** — refresh `keywords` / `states` / `role` / `path_globs` when triggers changed
- **Delete** — remove the row

Do **not** leave a skill on disk without a route row. Do **not** put essay text in the shard — pick index only.

### 3 — Registry (architecture / coding-practice only)

Edit `Devlog/Kit/Guideline/Guideline-Skills-Registry.md`:

- Add / update / remove row in **Architecture** or **Coding-practice** inventory table
- Set **Routing role** or **Routing trigger**
- Update **Routing defaults** section if baseline, state map, or conditional triggers change
- Keep the matching `_route` shard `role` / `states` / `keywords` aligned with registry

Skip this step for `features/`, `devlog/`, `assistant/` (route + README only).

### 4 — README

`.cursor/skills/kit/README.md` — row under the correct category table (alphabetical within section). Human catalog; not the pick hot path.

### 5 — skill-orchestrator

`.cursor/skills/kit/assistant/agent/skill-orchestrator/SKILL.md` — update **only** when pick protocol or shard-open rules change. Prefer `_route` + registry as authority; keep orchestrator as workflow + pointer.

### 6 — Manifests

- `Devlog/Kit/Guideline/Feature-Manifest-Template.md` — example `skills:` keys if skill is commonly manifest-listed
- Grep `Devlog/Kit/Feature/**/*-Manifest.md` for skill `name`; update on rename

### 7 — Cross-links

Update peer skills that cite this skill in `description` or body (one hop).

### 8 — Verify

```powershell
.cursor/skills/kit/assistant/meta/guideline-skills-sync/scripts/verify-guideline-skills.ps1
```

Fix all reported gaps before finishing.

---

## Pair with @update-skills

When `@update-skills` **creates** or **extends** any project skill, **Phase 5 must end with this sync** (route row always; registry when architecture/coding-practice) — same chat, no user re-ask.

---

## Output (after sync)

```markdown
## Guideline-skills sync done
- Skill: `@name` (created | updated | renamed)
- Route shard: [file] [yes]
- Registry: [yes | skipped — not guideline category]
- README: [yes]
- skill-orchestrator: [yes | skipped — no protocol change]
- Manifests: [N files | template only | none]
- Verify script: [pass | fixed …]
```

---

## Invoke

- `@guideline-skills-sync` after editing any project skill
- Automatic via `.cursor/rules/kit/guideline-skills-sync.mdc` when guideline `SKILL.md` paths are edited (route sync still required for other categories via this skill / `@update-skills`)
