# Cursor subagents (orchestrator workers)

Project subagents for the **delegate-only** orchestrator pipeline. The parent orchestrator (`@roblox-orchestrator` on **whatever front-tier model the user picked**) spawns these — they are **not** skills.

| Subagent | File | Model | Writes `src/**`? |
|----------|------|-------|------------------|
| `luau-explore` | `luau-explore.md` | `composer-2.5-fast` | No (read-only) |
| `luau-implementer` | `luau-implementer.md` | `composer-2.5-fast` | **Yes** — only this one |
| `luau-verifier` | `luau-verifier.md` | `composer-2.5-fast` | No (read-only) |

**Manager skill:** `.cursor/skills/kit/assistant/agent/roblox-orchestrator/SKILL.md`  
**Design doc:** `Devlog/Kit/Sketch/agent design.md`  
**Phase 2 rule:** `.cursor/rules/kit/orchestrator-delegate-only.mdc`

Manager model = chat picker (any front-tier). Worker models = this table / agent frontmatter only.

## Invoke

```text
/luau-implementer …
/luau-verifier …
/luau-explore …
```

Or let the manager spawn them via Task after you say `go`.

## User overrides

| Phrase | Effect |
|--------|--------|
| `delegate to luau-implementer` | Force worker spawn if manager codes inline |
| `orchestrator bypass` / `manager implement` | One scoped parent edit in manager chat, then delegate-only resumes |
| `stop orchestrator` / `normal mode` | Exit orchestrator pipeline for this session |

**Not the same as** small-change bypass (`Orchestrator: bypassed (small change)`) — that skips orchestration entirely for typos and one-liners.
