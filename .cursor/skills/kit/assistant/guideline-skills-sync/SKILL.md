---
name: guideline-skills-sync
description: >-
  [Assistant][Meta] Keeps architecture/ and coding-practice/ skills in sync with Guideline-Skills-Registry,
  README, feature-routing, manifest template, and cross-links. Use when adding, renaming, or materially updating
  any SKILL.md under .cursor/skills/architecture/ or coding-practice/; after @update-skills creates those
  skills; keywords sync registry, new architecture skill, guideline skills. NOT for features/ or devlog/ skills
  alone (extend README row only) unless they affect registry routing.
disable-model-invocation: true
---

# Guideline skills sync

Run **every time** a skill under `architecture/` or `coding-practice/` is **created, renamed, or materially updated** (triggers, routing role, NOT for typo-only edits).

**Source of truth:** `Devlog/Guideline/Guideline-Skills-Registry.md`

---

## Pipeline (do not skip steps)

```
Guideline-skills sync:
- [ ] 1 — Inventory change
- [ ] 2 — Registry
- [ ] 3 — README
- [ ] 4 — feature-routing (if routing role changed)
- [ ] 5 — Manifest template + feature manifests
- [ ] 6 — Cross-links
- [ ] 7 — Verify script
```

### 1 — Inventory change

Read the changed `SKILL.md` frontmatter: `name`, `description`, routing implications.

### 2 — Registry

Edit `Devlog/Guideline/Guideline-Skills-Registry.md`:

- Add / update / remove row in **Architecture** or **Coding-practice** inventory table
- Set **Routing role** or **Routing trigger**
- Update **Routing defaults** section if baseline, state map, or conditional triggers change

### 3 — README

`.cursor/skills/README.md` — row under **Architecture** or **Coding practice** (alphabetical within section).

### 4 — feature-routing

`.cursor/skills/assistant/feature-routing/SKILL.md` — update **only** when registry routing defaults changed and skill body still duplicates tables. Prefer registry as authority; keep skill as workflow + pointer to registry.

### 5 — Manifests

- `Devlog/Guideline/Feature-Manifest-Template.md` — example `skills:` keys if skill is commonly manifest-listed
- Grep `Devlog/Feature/**/*-Manifest.md` for skill `name`; update on rename

### 6 — Cross-links

Update peer skills that cite this skill in `description` or body (e.g. `exploit-checklist` ↔ `shared-vs-server-security`).

### 7 — Verify

```powershell
.cursor/skills/assistant/guideline-skills-sync/scripts/verify-guideline-skills.ps1
```

Fix all reported gaps before finishing.

---

## Pair with @update-skills

When `@update-skills` **creates** or **extends** a skill in `architecture/` or `coding-practice/`, **Phase 5 must end with this sync** (same chat, no user re-ask).

---

## Output (after sync)

```markdown
## Guideline-skills sync done
- Skill: `@name` (created | updated | renamed)
- Registry: [yes]
- README: [yes]
- feature-routing: [yes | skipped — no routing change]
- Manifests: [N files | template only | none]
- Verify script: [pass | fixed …]
```

---

## Invoke

- `@guideline-skills-sync` after editing guideline skills
- Automatic via `.cursor/rules/guideline-skills-sync.mdc` when `architecture/` or `coding-practice/` `SKILL.md` is edited
