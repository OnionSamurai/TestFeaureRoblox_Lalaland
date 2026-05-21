---
name: sensitive-debug-triage
description: >-
  [Luau][DebugLog] Classifies new/changed logs with `sensitive` plus `debugWeight` 1–5 per `DebugLog`/`LogPolicy`
  architecture. Use when touching `src/**` logging in battle/client/server contexts or user mentions prod safety,
  exploit surface, log noise. NOT for pure UI layout refactors with no telemetry; NOT a substitute for gameplay
  design—use idea-* or game-balance skills when scope is product not logging.
disable-model-invocation: true
---

# Sensitive Debug Triage

Use this skill when the user asks to add or review logs, reduce log noise, or improve production safety.

Primary references:
- `Devlog/Feature/Architecture/Central-DebugLog-Architecture.md`
- `src/shared/Debug/DebugLog.luau`
- `src/shared/config/LogPolicy.luau`

## Core Rules

1. Every new or changed debug event must be triaged on two axes:
   - `sensitive`: `true` or `false`
   - `debugWeight`: integer `1..5`
2. In production:
   - never emit sensitive debug payloads to client-visible channels.
   - prefer operational `WARN/ERROR` logs that are sanitized.
3. Use centralized `DebugLog` API with stable scope/event names and compact context.
4. Keep correlation keys when useful: `sessionId`, `requestId`, `playerId`.

## Sensitivity Classification

Mark `sensitive = true` when log context includes any of:
- internal decision branches that reveal anti-abuse/business logic
- detailed runtime state snapshots not needed for end users
- exploit-relevant timing/order internals
- debug payloads intended only for developer diagnosis

Mark `sensitive = false` when the log is:
- operationally necessary for production triage
- sanitized and minimal
- safe if observed by clients/attackers

## Debug Weight Scale (1-5)

Assign exactly one weight:

- `1` Critical incident signal  
  Production-actionable failure/security signal. Usually `ERROR` or high-value `WARN`.

- `2` Important operational warning  
  Degraded behavior worth retaining in production if sanitized.

- `3` Workflow milestone  
  Useful state transition in dev/qa; optional in production.

- `4` Diagnostic detail  
  Developer-focused branch/decision trace; typically sensitive.

- `5` Verbose frame/loop trace  
  High-frequency or deep internals; strongest candidate for dev-only + throttling.

## Action Matrix

Given (`sensitive`, `debugWeight`), apply:

- `sensitive=true` + `weight>=3`:
  - use sensitive logger method (for example `debugSensitive` / `warnSensitive`)
  - block from production emission paths
  - do not replicate to client debug remotes in production

- `sensitive=true` + `weight<=2`:
  - keep only if essential for incident handling
  - sanitize context aggressively
  - prefer server-only visibility

- `sensitive=false` + `weight<=2`:
  - allowed for production with compact context
  - keep stable event names and correlation ids

- `sensitive=false` + `weight>=3`:
  - dev/studio preferred
  - gate behind level/toggle; avoid production noise

## Output Contract When Reviewing Logs

When asked to review or design logs, return a compact list per event:
- `scope`
- `event`
- `sensitive` (`true|false`)
- `debugWeight` (`1..5`)
- `prodAction` (`ship`, `ship-sanitized`, `dev-only`, `drop`)
- short rationale (one line)

## Implementation Checklist

- [ ] Uses `DebugLog.scope(...)` with stable scope name
- [ ] Event name is stable and action/result-oriented
- [ ] `sensitive` decision recorded
- [ ] `debugWeight` assigned 1..5
- [ ] Production behavior defined (ship/sanitize/dev-only/drop)
- [ ] Correlation ids included when needed
- [ ] No high-frequency spam without throttle/gate
