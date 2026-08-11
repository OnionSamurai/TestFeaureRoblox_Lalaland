# Skills route map (Tier-1 pick index)

**Purpose:** let `@skill-orchestrator` pick skills by **facets** without reading every `SKILL.md` body.

**Not this:** human inventory → `.cursor/skills/kit/README.md`. Architecture authority for *what exists in guideline set* → `Devlog/Kit/Guideline/Guideline-Skills-Registry.md`. Full instructions → `SKILL.md` (Tier-2, load only after pick).

---

## Hard rules

1. **Pick from shards only** — never open all `SKILL.md` files to discover candidates.
2. **Open only matching shards** — see [Which shard to open](#which-shard-to-open).
3. **Load bodies only for the pack** — Must (+ chosen Optional), cap ~8 Must.
4. **Every project skill has one route row** — enforced by verify script + `@guideline-skills-sync`.
5. **Registry wins** on architecture/coding-practice *routing role* conflicts; fix the shard to match registry (do not invent roles only in the skill body).

---

## Entry fields

| Field | Required | Meaning |
|-------|----------|---------|
| `name` | yes | Frontmatter `name` (kebab-case) |
| `body` | yes | Path under `.cursor/skills/kit/` to `SKILL.md` (e.g. `architecture/foo/SKILL.md`) |
| `role` | yes | `baseline` \| `state` \| `conditional` \| `catalog` \| `meta` |
| `states` | no | Chat states that add this skill (empty = not state-default) |
| `keywords` | no | Task tokens that hit this skill (lowercase phrases OK) |
| `path_globs` | no | Repo path patterns that suggest this skill |
| `never_with` | no | Optional conflict names (skip if other is Must) |

---

## Which shard to open

| Ask shape | Open |
|-----------|------|
| `src/**` impl, network, profile, security | `architecture.yaml` + usually `coding-practice.yaml` |
| UI / VFX / mocktest / balance / assets | `features.yaml` |
| Packages, tests, review, logging, `@updatedoc` | `coding-practice.yaml` |
| Vault / canvas / bases / URL scrape | `devlog.yaml` |
| Orchestrate / idea / quiz / explain / skill maintenance | `assistant.yaml` |
| Unknown / cross-cutting | Open shards from Frame `Touches`; never open all five unless needed |

---

## Pick algorithm (orchestrator)

1. **Frame** → state, paths, ~5 keywords, change type.
2. **Open** 1–3 shards from the table above (not README, not all SKILL bodies).
3. **Intersect** `states` ∪ keyword hits ∪ `path_globs` → candidate names.
4. **Union** feature manifest `skills.always` + `skills.<state>`.
5. **Add** `role: baseline` when editing `src/**` (from architecture shard).
6. **Dedupe / cap** → emit Must / Optional / Skip.
7. **Read** only those `body` paths (Tier-2).

---

## Sync when skills change

Any **create / rename / material update** of a project skill → update the matching shard row, then run:

```powershell
.cursor/skills/kit/assistant/meta/guideline-skills-sync/scripts/verify-guideline-skills.ps1
```

Owner skill: `@guideline-skills-sync` (all categories for route rows; registry still architecture + coding-practice only).  
Also required from `@update-skills` Phase 5 after create/extend.
