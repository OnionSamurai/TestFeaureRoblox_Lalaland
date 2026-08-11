---
title: "Guideline skills registry"
date: 2026-06-18
feature_area: architecture
doc_type: reference
status: active
tags:
  - devlog/guideline
  - agent/routing
related:
  - "[[Guideline/Feature-Manifest-Template]]"
  - "[[Feature/README]]"
---

# Guideline skills registry

**Authoritative inventory** for `architecture/` and `coding-practice/` skills.  
When adding or renaming a skill in those folders, run **`@guideline-skills-sync`** (or follow `.cursor/rules/guideline-skills-sync.mdc`).

`@feature-routing` reads this file for baseline, state→architecture, and coding-practice triggers. **Registry wins** over stale copies elsewhere.

---

## Architecture skills (inventory)

| `name` | Path | Routing role |
|--------|------|----------------|
| `scope-layer-design` | `architecture/scope-layer-design/SKILL.md` | **baseline** — almost every impl |
| `repo-folder-map` | `architecture/repo-folder-map/SKILL.md` | **baseline** |
| `shared-vs-server-security` | `architecture/shared-vs-server-security/SKILL.md` | **baseline** |
| `feature-module-packing` | `architecture/feature-module-packing/SKILL.md` | state `new-feature` |
| `remote-networking` | `architecture/remote-networking/SKILL.md` | state `wiring`, `network` |
| `data-service-profile` | `architecture/data-service-profile/SKILL.md` | state `profile` |
| `session-profile-source-of-truth` | `architecture/session-profile-source-of-truth/SKILL.md` | state `profile` |
| `exploit-checklist` | `architecture/exploit-checklist/SKILL.md` | conditional — exploit audit, hardening remotes/features |

---

## Coding-practice skills (inventory)

| `name` | Path | Routing trigger |
|--------|------|-----------------|
| `package-docs` | `coding-practice/package-docs/SKILL.md` | `require(Packages.*)` / Wally APIs |
| `code-review` | `coding-practice/code-review/SKILL.md` | review, ship-ready, merge check |
| `testez-spec` | `coding-practice/testez-spec/SKILL.md` | spec, regression, lock bug |
| `sensitive-debug-triage` | `coding-practice/sensitive-debug-triage/SKILL.md` | logging / DebugLog in `src/**` |
| `updatedoc` | `coding-practice/updatedoc/SKILL.md` | explicit doc sync / `@updatedoc` |

---

## Routing defaults (`@feature-routing`)

### Baseline architecture (dedupe with manifest `skills.always`)

- `scope-layer-design`
- `repo-folder-map`
- `shared-vs-server-security`

### State → extra architecture

| State | Add |
|-------|-----|
| `new-feature` | `feature-module-packing` |
| `wiring` | `remote-networking` |
| `network` | `remote-networking` |
| `profile` | `data-service-profile`, `session-profile-source-of-truth` |

### Conditional architecture (not state-default)

| Trigger | Add |
|---------|-----|
| exploit audit, security hardening, anti-cheat review | `exploit-checklist` |

### Coding-practice (conditional)

See inventory table above — add when trigger matches task.

---

## Sync checklist (mandatory on add/rename/update)

When any row in this registry changes:

1. **This file** — row added/updated/removed; routing tables adjusted if role changed
2. **`.cursor/skills/README.md`** — matching category table row
3. **`@feature-routing`** — only if routing role or state map changed (prefer editing **this registry**; trim duplicate tables in skill)
4. **`Devlog/Guideline/Feature-Manifest-Template.md`** — example YAML if new skill is commonly listed in manifests
5. **Related skills** — cross-links in `description` or body (one hop)
6. **Feature manifests** — grep `Devlog/Feature/**/*-Manifest.md` for old `name`; update if renamed
7. **Verify** — run `.cursor/skills/assistant/guideline-skills-sync/scripts/verify-guideline-skills.ps1`

Renaming: chase old `name` in registry, README, manifests, `feature-routing`, and cross-links.
