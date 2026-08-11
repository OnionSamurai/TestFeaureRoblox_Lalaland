---
name: code-review
description: >-
  [Luau][Roblox] Two-pass code review for this repo — **dev** (quality + mocktest hygiene) and
  **production** (cleanup / ship-readiness: mocktest must not ship, mock data gated, Rojo prod tree).
  Use when the user asks for code review, dev review, production review, prod cleanup review,
  "ready to ship", or before merging a feature branch. Pair with `@package-docs`, `@shared-vs-server-security`,
  `@sensitive-debug-triage`, `@mocktest-feature-mirror`. NOT for implementing fixes unless the user asks — report findings and suggest cleanup.
disable-model-invocation: true
---

# Code review (dev + production)

Review **changed files** (or the scope the user names). Default to **dev** unless the user says **production**, **prod cleanup**, or **ready to ship**.

| Mode | User says | Goal |
|------|-----------|------|
| **Dev** | "dev review", "review this branch" | Correctness, repo conventions, mocktest in the right layer |
| **Production** | "production review", "prod cleanup", "ready to ship" | **Nothing mocktest/dev leaks** into `production.project.json` builds; actionable cleanup list |

**Canonical refs:** `@mocktest-feature-mirror` · `src/shared/Mocktest/README.md` · `Devlog/Feature/Moocktestlist/Featurelist.md` · `.cursor/rules/mocktest-temporary-workflow.mdc` · `.cursor/rules/default-production-project-sync.mdc`

---

## Workflow (agent)

1. **Confirm mode** — dev or production (ask if unclear).
2. **Gather diff** — `git diff`, named files, or PR diff; note touched paths.
3. **Run production gates** (production mode only) — section below + `reference.md` greps.
4. **Apply shared checklist** — both modes.
5. **Report** using the output contract — end production reviews with a **Cleanup suggestions** block the user can execute or delegate.

Do **not** auto-delete mocktests or flip prod config unless the user explicitly asks to implement cleanup.

---

## Production review = cleanup review

Production mode answers: *"If we `rojo build production.project.json` today, is dev/mocktest stuff safely separated?"*

### P0 — Ship blockers (must fix before prod)

| Check | What to verify |
|-------|----------------|
| **Rojo prod tree** | `production.project.json` has **no** `ServerScriptService.Mocktest`, **no** `StarterPlayerScripts.Mocktest`, **no** `ReplicatedStorage.DevTools`. |
| **Rojo sync** | Any non-mocktest change in `default.project.json` is mirrored in `production.project.json` (rule: `@default-production-project-sync`). |
| **Prod requires mocktest** | **No** `require` from `src/server/**` or `src/client/**` into `Shared.Mocktest` / `src/shared/Mocktest/**`. Allowed only from `*_mocktest` or documented dev bridges. |
| **Mocktest scripts in prod tree** | New `*Mocktest*` modules live under `src/client_mocktest/` or `src/server_mocktest/`, not under `src/client/` or `src/server/`. |
| **Live place policy** | `MocktestPolicy.ALLOWED_PLACE_IDS` must **not** include the live player-facing place id. |
| **Mock profile off for prod** | `MockProfile/Config.luau`: `UseMockDataService` must be **`false`** before shipping (today `ProfileService` only applies mock store when **Studio + flag** — still flag `true` as cleanup). |
| **Preview autostart** | `MocktestEntry.client.luau`: `AUTOSTART_CARD_HAND_UI_PREVIEW` must be **`false`** (preview lives in `client_mocktest/` only). |
| **Secrets / authority** | No new authoritative logic or validation only on client; no sensitive debug to clients (`@sensitive-debug-triage`). |

### P1 — Cleanup strongly recommended

| Check | Action to suggest |
|-------|-------------------|
| **Dev harness in `src/client/`** | No `*Mocktest*`, `*Preview*` bootstraps, or `BattleModeTest` under `src/client/` — those belong in `client_mocktest/` (omitted from prod Rojo). |
| **Mock-only remotes** | `Remotes/init.luau` entries such as `BattleRadiusSpawnMocktest`, `MocktestKillActiveSummonSwitch` — harmless if unused; suggest removing for zero prod surface. |
| **Shared mock blocks** | `src/shared/Mocktest/**` ships in both trees — OK if **never required** from prod code; grep and confirm. |
| **MocktestPolicy in prod** | Module ships; ensure no prod code calls it to enable dev behavior except documented gates. |
| **Placeholder assets** | `SummonA`/`B`/`C` under `Assets` — confirm intentional for prod or replace with real assets. |
| **Featurelist** | Mocktest add/remove/convert → `Devlog/Feature/Moocktestlist/Featurelist.md` updated. |
| **Stale mocktests** | User asked to promote feature → suggest deleting mocktest wiring + list entry. |

### P2 — Hygiene (note, don't block)

- `BuildFlags.BuildChannel = "production"` present only in `production.project.json` (expected).
- Comments referencing mocktest in prod modules — OK if behavior is prod-safe.
- `LogPolicy` / `DebugLog` levels appropriate for `BuildChannel` production (`WARN` floor).

---

## Dev review checklist

Run **production P0/P1** lightly (catch accidents early), then:

| Area | Look for |
|------|----------|
| **Mocktest layers** | Use `@mocktest-feature-mirror` category + layer table; blocks → `shared/Mocktest/`; wiring → `*_mocktest/`; update Featurelist under correct category. |
| **Janitor** | Connections/instances/promises cleaned (`@janitor-cleanup` rule). |
| **Packages** | APIs from `Devlog/Tooling/package-docs/` (`@package-docs`), not invented. |
| **Security** | Shared vs server placement (`@shared-vs-server-security`); server re-validates client intent. |
| **Scope** | No drive-by refactors; mocktest stays temporary until user promotes. |
| **Rojo** | If `default.project.json` changed, prod mirror per sync rule. |
| **Docs** | Feature/mocktest inventory updated when behavior changed. |

---

## Grep pass (production mode)

Run these (or equivalent) on the review scope; expand to full repo for release audits:

```text
# Prod code must not touch shared mock blocks
rg "Mocktest" src/server src/client --glob "!*_mocktest*"

# Mocktest modules only in mocktest folders
rg "Mocktest" src --glob "*.luau" | rg -v "mocktest|MocktestPolicy|MocktestBattleRadius|MockProfile"

# Rojo prod tree
rg "Mocktest|DevTools" production.project.json

# Policy / mock profile
rg "ALLOWED_PLACE_IDS|UseMockDataService|ENABLE_.*AUTOSTART" src
```

Full pattern list: `reference.md`.

---

## Output contract

Use this structure every time:

```markdown
## Code review — {Dev | Production}
**Scope:** {files / branch / PR}
**Verdict:** {Ship OK | Ship after cleanup | Dev OK | Needs work}

### Blockers (P0)
- …

### Warnings (P1)
- …

### Notes (P2)
- …

### Cleanup suggestions  <!-- required for Production mode -->
1. …
2. …

### Looks good
- …
```

**Production mode:** always include **Cleanup suggestions** as numbered, actionable steps (e.g. "Set `UseMockDataService = false`", "Remove mock remote from `Remotes/init.luau`", "Confirm no mocktest requires from `src/client`/`src/server`"). Offer to implement only if the user asks.

**Severity:** P0 = would ship dev/mocktest behavior or break prod authority; P1 = should clean before release; P2 = optional polish.

---

## Pair skills

| Need | Skill |
|------|-------|
| Package APIs | `@package-docs` |
| Client-visible modules | `@shared-vs-server-security` |
| Logs in prod | `@sensitive-debug-triage` |
| UI 1080p | `@roblox-hud-1080p` |
| Mocktest placement / mirror | `@mocktest-feature-mirror` |
| Exploit / authority audit | `@exploit-checklist` |
| Rojo default ↔ prod | rule `default-production-project-sync` |
