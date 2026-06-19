# Project Cursor skills

All project skills live under **`.cursor/skills/`**, grouped by category. Invoke by **`@skill-name`** (frontmatter `name`) or attach the **`SKILL.md`** path with `@`.

## Architecture

Cross-cutting system design — boundaries, placement, networking, persistence. **Mocktest layout:** `Devlog/Feature/Moocktestlist/Mocktest-Structure.md`.

| Skill | Path |
|-------|------|
| `data-service-profile` | `architecture/data-service-profile/SKILL.md` |
| `exploit-checklist` | `architecture/exploit-checklist/SKILL.md` |
| `feature-module-packing` | `architecture/feature-module-packing/SKILL.md` |
| `remote-networking` | `architecture/remote-networking/SKILL.md` |
| `repo-folder-map` | `architecture/repo-folder-map/SKILL.md` |
| `scope-layer-design` | `architecture/scope-layer-design/SKILL.md` |
| `session-profile-source-of-truth` | `architecture/session-profile-source-of-truth/SKILL.md` |
| `shared-vs-server-security` | `architecture/shared-vs-server-security/SKILL.md` |

## Features

Game mechanics and product-facing systems — battle, VFX, assets, UI, balance.

| Skill | Path |
|-------|------|
| `skill-effect-pipeline` | `features/skill-effect-pipeline/SKILL.md` |
| `vfx-broadcast` | `features/vfx-broadcast/SKILL.md` |
| `vfx-orchestrator-wiring` | `features/vfx-orchestrator-wiring/SKILL.md` |
| `vfxstudio-asset-backup` | `features/vfxstudio-asset-backup/SKILL.md` |
| `asset-batch-assignment` | `features/asset-batch-assignment/SKILL.md` |
| `roblox-hud-1080p` | `features/roblox-hud-1080p/SKILL.md` |
| `studio-scrape-to-ui` | `features/studio-scrape-to-ui/SKILL.md` |
| `ui-class-pipeline` | `features/ui-class-pipeline/SKILL.md` |
| `game-balance-design-factory` | `features/game-balance-design-factory/SKILL.md` |
| `maximum-simplicity` | `features/maximum-simplicity/SKILL.md` |
| `mocktest-feature-mirror` | `features/mocktest-feature-mirror/SKILL.md` |
| `input-collision-check` | `features/input-collision-check/SKILL.md` |

## Coding practice

Repo conventions — packages, tests, logging, doc sync.

| Skill | Path |
|-------|------|
| `code-review` | `coding-practice/code-review/SKILL.md` |
| `package-docs` | `coding-practice/package-docs/SKILL.md` |
| `testez-spec` | `coding-practice/testez-spec/SKILL.md` |
| `sensitive-debug-triage` | `coding-practice/sensitive-debug-triage/SKILL.md` |
| `updatedoc` | `coding-practice/updatedoc/SKILL.md` |

## Devlog

Obsidian vault syntax and Devlog plugin habits (Kepano skills + project overlay).

| Skill | Path |
|-------|------|
| `obsidian-markdown` | `devlog/obsidian-markdown/SKILL.md` |
| `obsidian-bases` | `devlog/obsidian-bases/SKILL.md` |
| `obsidian-devlog-plugins` | `devlog/obsidian-devlog-plugins/SKILL.md` |
| `json-canvas` | `devlog/json-canvas/SKILL.md` |
| `defuddle` | `devlog/defuddle/SKILL.md` |
| `obsidian-cli` | `devlog/obsidian-cli/SKILL.md` |

## Assistant

Conversation modes — clarify, explain code, refine ideas, end-of-session distill (not implementation).

| Skill | Path |
|-------|------|
| `feature-routing` | `assistant/feature-routing/SKILL.md` |
| `guideline-skills-sync` | `assistant/guideline-skills-sync/SKILL.md` |
| `quiz` | `assistant/quiz/SKILL.md` |
| `explain-code` | `assistant/explain-code/SKILL.md` |
| `idea-refiner` | `assistant/idea-refiner/SKILL.md` |
| `idea-tradeoff` | `assistant/idea-tradeoff/SKILL.md` |
| `update-skills` | `assistant/update-skills/SKILL.md` |

**Implementation routing:** `@feature-routing` — chat **state** + per-feature **manifests** (`Devlog/Feature/**/*-Manifest.md`) + guideline skills from **`Devlog/Guideline/Guideline-Skills-Registry.md`**. Template: `Devlog/Guideline/Feature-Manifest-Template.md`. After adding/updating architecture or coding-practice skills, run **`@guideline-skills-sync`**.

## Adding a skill

1. Pick the category folder above (or propose a new one in a PR).
2. Create `category/skill-name/SKILL.md` with YAML `name` + `description`.
3. Add a row to this README.
4. Prefer `@skill-name` in docs; use full path only when linking from non-Cursor files.

## Refresh Kepano Obsidian skills

See `Devlog/Guideline/Obsidian-Devlog-Workflow.md` — copies land in **`devlog/`**, not the skills root.
