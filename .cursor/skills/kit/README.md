# Project Cursor skills

All project skills live under **`.cursor/skills/`**, grouped by category. Invoke by **`@skill-name`** (frontmatter `name`) or attach the **`SKILL.md`** path with `@`.

**Pick index (Tier-1):** `.cursor/skills/kit/_route/` — sharded YAML used by `@skill-orchestrator` (do not scan every `SKILL.md` to discover). Schema: `_route/SCHEMA.md`.  
**This README** is the human catalog only — not the pick hot path.

## Architecture

Cross-cutting system design — boundaries, placement, networking, persistence. **Mocktest layout:** `Devlog/Kit/Feature/Moocktestlist/Mocktest-Structure.md`.

| Skill | Path |
|-------|------|
| `cross-server-messaging` | `architecture/cross-server-messaging/SKILL.md` |
| `data-service-profile` | `architecture/data-service-profile/SKILL.md` |
| `exploit-checklist` | `architecture/exploit-checklist/SKILL.md` |
| `feature-module-packing` | `architecture/feature-module-packing/SKILL.md` |
| `horde-path-sharing` | `architecture/horde-path-sharing/SKILL.md` |
| `lobby-match-teleport` | `architecture/lobby-match-teleport/SKILL.md` |
| `remote-batch-overhead` | `architecture/remote-batch-overhead/SKILL.md` |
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
| `extract-vfx` | `features/extract-vfx/SKILL.md` |
| `vfx-modifiable-params` | `features/vfx-modifiable-params/SKILL.md` |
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
| `obsidian-markdown` | `Devlog/obsidian-markdown/SKILL.md` |
| `obsidian-bases` | `Devlog/obsidian-bases/SKILL.md` |
| `obsidian-devlog-plugins` | `Devlog/obsidian-devlog-plugins/SKILL.md` |
| `json-canvas` | `Devlog/json-canvas/SKILL.md` |
| `defuddle` | `Devlog/defuddle/SKILL.md` |
| `obsidian-cli` | `Devlog/obsidian-cli/SKILL.md` |

## Assistant

Conversation modes and agent pipeline — see **`assistant/README.md`** for the `agent/` vs `manual/` vs `meta/` split.

### Agent (auto-applied)

| Skill | Path |
|-------|------|
| `skill-orchestrator` | `assistant/agent/skill-orchestrator/SKILL.md` |
| `roblox-orchestrator` | `assistant/agent/roblox-orchestrator/SKILL.md` |

### Manual (user-invoked)

| Skill | Path |
|-------|------|
| `blockmap` | `assistant/manual/blockmap/SKILL.md` |
| `coreloop` | `assistant/manual/coreloop/SKILL.md` |
| `expdesign` | `assistant/manual/expdesign/SKILL.md` |
| `explain-code` | `assistant/manual/explain-code/SKILL.md` |
| `gameidea` | `assistant/manual/gameidea/SKILL.md` |
| `idea-refiner` | `assistant/manual/idea-refiner/SKILL.md` |
| `idea-tradeoff` | `assistant/manual/idea-tradeoff/SKILL.md` |
| `quiz` | `assistant/manual/quiz/SKILL.md` |

### Meta (maintenance)

| Skill | Path |
|-------|------|
| `guideline-skills-sync` | `assistant/meta/guideline-skills-sync/SKILL.md` |
| `update-skills` | `assistant/meta/update-skills/SKILL.md` |

**Skill picker:** `@skill-orchestrator` — thin always-on rule + triage; open 1–3 `_route/*.yaml` shards + manifests → must/optional/skip pack → load only those bodies. Registry: `Devlog/Kit/Guideline/Guideline-Skills-Registry.md` (architecture authority). Rule: `.cursor/rules/kit/skill-orchestrator.mdc`.

**Engineering manager (on-demand):** pick any front-tier model → `@roblox-orchestrator` → `go` → `.cursor/agents/luau-*` workers. Rule: `.cursor/rules/kit/orchestrator-delegate-only.mdc`. Design: `Devlog/Kit/Sketch/agent design.md`.

After **any** project skill create/rename/material update, run **`@guideline-skills-sync`** (route shard always; registry when `architecture/` or `coding-practice/`).

## Adding a skill

1. Pick the category folder above (or propose a new one in a PR).
2. Create `category/skill-name/SKILL.md` with YAML `name` + `description`.
3. Add a row to this README.
4. Add a Tier-1 row in `.cursor/skills/kit/_route/<category>.yaml` (see `_route/SCHEMA.md`).
5. Run `@guideline-skills-sync` (verify script).
6. Prefer `@skill-name` in docs; use full path only when linking from non-Cursor files.

## Refresh Kepano Obsidian skills

See `Devlog/Kit/Guideline/Obsidian-Devlog-Workflow.md` — copies land in **`Devlog/`**, not the skills root.
