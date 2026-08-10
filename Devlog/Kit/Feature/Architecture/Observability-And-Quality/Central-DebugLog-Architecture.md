---
title: "Central DebugLog architecture"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/debug-logging
packages: []
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/MCP-Debugging-Workflow]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
---
## Packages in use

> [!note]- This note
> **Why:** **`DebugLog`** is first-party — **no** Wally package.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

# Central DebugLog architecture

Single reference for **`DebugLog`** (runtime API), **`LogPolicy`** (defaults), and how this relates to **review policy** (`debugWeight`, sensitivity). Source of truth for behavior is always **`src/shared/Debug/DebugLog.luau`** and **`src/shared/config/LogPolicy.luau`** — this note stays aligned with those files.

---

## Goals

- One structured logging API (`scope` → `event` + `message` + optional **`context`** table).
- Levels map to filtering; optional **sensitive** variants respect production policy.
- In-memory ring buffer for recent records (`getRecent`, `getBySession`).
- Studio vs production behavior controlled without scattering `if production` across features.

---

## Modules (repo paths)

| Piece | Path |
|-------|------|
| Logger + buffer | `src/shared/Debug/DebugLog.luau` |
| Default min level, buffer size, sensitive toggle | `src/shared/config/LogPolicy.luau` |

Require pattern (typical):

```lua
local DebugLog = require(path.to.Shared.Debug.DebugLog)
local Log = DebugLog.scope("MyScope")
Log:warn("event_name", "short message", { playerId = player.UserId })
```

---

## Log record shape

Each emitted record (when not filtered out) looks like this **conceptually**:

| Field | Meaning |
|-------|---------|
| `seq` | Monotonic sequence number in the local buffer. |
| `level` | `ERROR` \| `WARN` \| `INFO` \| `DEBUG` \| `TRACE`. |
| `scope` | Stable string from `DebugLog.scope("…")`. |
| `event` | Short machine-oriented event key (same line as message in output). |
| `message` | Human-readable detail. |
| `ts` | Milliseconds (`DateTime.now().UnixTimestampMillis`). |
| `context` | Optional dictionary; JSON-encoded on the log **line** when encodable. |

There is **no** built-in field named `debugWeight` or `sensitive` **on the record** — only inside **`context`** if you add them yourself. Review policy (below) uses those names as **conventions** for new code and reviews.

---

## Levels and filtering

`LogPolicy.Levels` assigns **numbers**:

- **ERROR = 1**, **WARN = 2**, **INFO = 3**, **DEBUG = 4**, **TRACE = 5**

A **threshold** is chosen (`minLevel` globally or per-scope via `setScopeMinLevel`). A line is emitted only if:

```text
levelValue <= threshold
```

So **lower number = more severe**, and the threshold is the **maximum numeric level** that still passes (everything **more severe or equal** in that ordering passes… actually “equal” at boundary: TRACE is 5, threshold must be **≥ 5** for TRACE to pass).

**Important:** Default Studio behavior uses **`getMinLevelName()` → `"DEBUG"`** (value **4**). Then **`TRACE` (5)** does **not** satisfy `5 <= 4`, so **`logger:trace(...)` is dropped** unless you raise the threshold (e.g. `DebugLog.setMinLevel("TRACE")`) or set a **per-scope** min level to **TRACE** for that scope.

Summary:

| If min level is… | You typically see… |
|------------------|---------------------|
| `WARN` (2) | ERROR, WARN |
| `DEBUG` (4) | ERROR, WARN, INFO, DEBUG — **not TRACE** |
| `TRACE` (5) | All levels including TRACE |

---

## Default min level (`LogPolicy`)

`LogPolicy.getMinLevelName()` returns:

- **`WARN`** if `ReplicatedStorage.BuildFlags.BuildChannel` string value is **`production`** (case-insensitive).
- **`DEBUG`** if **`RunService:IsStudio()`**.
- **`DEBUG`** if **`MocktestPolicy.enabled()`**.
- Otherwise **`WARN`**.

Sensitive logs: `LogPolicy.shouldEmitSensitiveLogs()` is **`false`** on production channel, **`true`** otherwise. When `false`, **`*Sensitive` logger methods return early** — no record, no print.

---

## Sensitive variants

`errorSensitive`, `warnSensitive`, `infoSensitive`, `debugSensitive`, `traceSensitive` use the same levels but mark the emission as sensitive; they are **suppressed** entirely when `shouldEmitSensitiveLogs()` is false.

Use non-sensitive methods for **sanitized, production-safe** messages when you still need visibility on prod.

---

## Output channel (`warn` vs `print`)

For lines that **do** emit:

- **ERROR** and **WARN** use Roblox **`warn(...)`**.
- **INFO**, **DEBUG**, **TRACE** use **`print(...)`**.

So severity affects both filtering and which Studio output channel receives the line.

---

## Buffer and queries

- Ring buffer size from **`LogPolicy.getBufferSize()`** (default **300**).
- **`DebugLog.getRecent(limit?)`** — last *n* records (or full buffer).
- **`DebugLog.getBySession(sessionId, limit?)`** — scans recent records whose **`context.sessionId`** matches.

---

## Review policy: `debugWeight` and sensitivity (not enforced by `DebugLog`)

The Cursor skill **`.cursor/skills/kit/coding-practice/sensitive-debug-triage/SKILL.md`** describes:

- **`sensitive`: boolean** — should this payload be treated as risky for prod / clients?
- **`debugWeight`: 1–5** — noise vs value for triage.

These are **design/review axes**. They are **not** validated by `DebugLog.luau`. If you want them on a record for tooling later, pass them inside **`context`** (e.g. `context = { debugWeight = 3, sensitive = false }`) **only if** your team agrees on the schema.

---

## Related

- **`[[Kit/Tooling/MCP-Debugging-Workflow]]`** — live inspection workflow alongside logs.
- **`[[Kit/Feature/README]]`** — Feature devlog map (Obsidian vault root `Devlog/`).
