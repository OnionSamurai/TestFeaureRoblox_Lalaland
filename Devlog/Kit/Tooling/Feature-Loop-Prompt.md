# Feature Loop Prompt (Cursor + Roblox MCP)

Use this template when starting a new feature so the agent implements, validates, and reports in one loop.

## New Feature Prompt

```md
Implement feature: <feature name>

Context:
- Goal: <what the player should experience>
- Scope files/folders: <paths to touch>
- Non-goals: <what must not change>

Execution requirements:
1. Implement end-to-end (not just plan).
2. Use Roblox MCP tools to verify runtime behavior.
3. Check for runtime errors and lints in touched files.
4. If issues are found, fix and re-verify.
5. Return:
   - Changed files
   - What was verified
   - Remaining risks (if any)
```

## Feedback Iteration Prompt

Use this after you manually test in Studio and want the next patch quickly.

```md
Feedback round <N>:
- Expected:
- Actual:
- Repro steps:
- Error output/console:
- Priority: blocker | high | medium | low

Please patch only related files, then re-run verification and report results.
```

## Definition of Done Checklist

- Feature behavior matches the goal.
- No new runtime errors in the tested path.
- No obvious regressions in touched flow.
- Lints are clean for modified files (or clearly reported).
- Manual test steps are listed for quick confirmation.

## Suggested Package Patterns (Project Convention)

- Cleanup/lifecycle logic: use Janitor (`package-docs/janitor.md`, `package-docs/CONVENTIONS.md`).
- Shared state/state transitions: use Charm (`package-docs/charm.md`, `package-docs/CONVENTIONS.md`).
- Collection/set operations: use Sift (`package-docs/PACKAGES_OVERVIEW.md`).

When adding new systems, prefer project-documented package patterns before custom utilities.
