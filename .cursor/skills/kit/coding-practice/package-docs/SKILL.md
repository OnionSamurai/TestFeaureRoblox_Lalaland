---
name: package-docs
description: >-
  [Luau][Roblox][Packages] Pick Wally packages by feature need — Janitor, Charm, Sift, Signal Plus,
  Networker, React, ProfileService, etc. Use when editing `src/**/*.luau`, choosing `require(Packages.*)`,
  or refactoring toward repo conventions. Read Devlog/Tooling/package-docs first; do not invent APIs from memory.
  NOT for Obsidian vault prose—obsidian-* skills. NOT for new deps unless user requests wally.toml changes.
---

# Package docs — consult Devlog first

Before suggesting **`require(Packages.*)`** or **`require(ServerPackages.*)`**, align with **`Devlog/Tooling/package-docs/`**. **Do not invent APIs from memory** — read the doc for every package you touch.

**Canonical docs (read in order when unsure):**

1. **`Devlog/Tooling/package-docs/CONVENTIONS.md`** — priority four.
2. **`Devlog/Tooling/package-docs/PACKAGES_OVERVIEW.md`** — inventory, versions, links.
3. **Per-package `*.md`** — API, examples, integration patterns.

Pair with **`janitor-cleanup`** rule for lifecycle cleanup on every feature.

---

## Feature type → package (quick picker)

Classify the task, then open the listed doc(s) before coding.

| Feature / task | Prefer | Also consider | Doc(s) |
|----------------|--------|---------------|--------|
| Connections, instances, threads, promises to cancel | `janitor` | — | `janitor.md` |
| Shared or reactive UI/game state | `charm` | `janitor` (effects/subscriptions) | `charm.md`, `janitor.md` |
| Unique ID lists, merge/filter/intersect sets | `sift` | — | `sift.md` |
| Custom module events, decoupled signals | `signalplus` | `janitor` (Disconnect on cleanup) | `signalplus.md`, `janitor.md` |
| Async chains, deferred work, `.andThen` flows | `promise` | `janitor` (cancel on destroy) | `promise.md` |
| React HUD, hand, inventory, roster UI | `react`, `reactroblox` | `janitor`, `reactflipper` (motion in React) | `react.md`, `janitor.md` |
| Card/UI motion, springs, tweens (non-React) | `flipper` | `ripple`, `janitor` | `flipper.md`, `ripple.md` |
| Typed remotes, RPC-style networking | `networker` | — | `networker.md` |
| Projectiles, raycasts, hit detection | `fastcastredux` | `janitor` | `fastcastredux.md` |
| Player save, profile load/release | `profileservice` | — | `profileservice.md` (**server only**) |
| DataStore size/rate limits | — | — | `Roblox-Platform-Storage-Limits.md` |
| Unit/regression tests (Lune / TestEZ) | `testez` | — | `testez` in `PACKAGES_OVERVIEW.md` |

**Common combos:** UI feature → `react` + `janitor`; battle state listener → `charm` + `signalplus` + `janitor`; asset ID dedupe → `sift`; remote handler → `networker` + server validate (`@remote-networking`).

---

## Priority stack (always weigh first)

| Need | Package (Wally key) | Doc |
|------|---------------------|-----|
| Lifecycle cleanup | `janitor` | `Devlog/Tooling/package-docs/janitor.md` |
| Shared / reactive state | `charm` | `Devlog/Tooling/package-docs/charm.md` |
| Unique sets of IDs | `sift` | `Devlog/Tooling/package-docs/sift.md` |
| Custom signals | `signalplus` | `Devlog/Tooling/package-docs/signalplus.md` |

Do **not** use ad-hoc globals or raw connections when these fit. Cite the doc section when the user asks *why*.

---

## Require paths (Rojo / Wally)

```lua
-- Shared (ReplicatedStorage.Packages)
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

-- Server-only (ServerScriptService.ServerPackages)
local ProfileService = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("profileservice"))
```

Names must match **`wally.toml`** keys. Cross-check **`default.project.json`** only for “module not found” — not for API choice.

---

## Workflow (agent)

1. **Classify** — cleanup? state? UI? networking? persistence? tests?
2. **Map** — use the feature-type table above + **CONVENTIONS**.
3. **Read** — open each relevant `Devlog/Tooling/package-docs/*.md` (attach with `@` in Cursor if helpful).
4. **Recommend** — `require` paths and patterns from the doc, not from training data.
5. **Suggest proactively** — when adding a feature, name the package and doc; offer to wire it (e.g. Janitor linked to character).

---

## Obsidian vault paths (same content)

From vault root **`Devlog/`**: **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`**, **`[[Tooling/package-docs/CONVENTIONS]]`**, **`[[Tooling/package-docs/janitor]]`**, etc.

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Where to put the module file | `@repo-folder-map` |
| shared vs server authority | `@shared-vs-server-security` |
| Remote create/handler patterns | `@remote-networking` |
| Profile write gate / join races | `@data-service-profile` |

---

## Out of scope

- **Replacing docs from memory** — **`PACKAGES_OVERVIEW.md`** is the version source.
- **New Wally deps** — suggest only from the documented set unless the user asks to extend **`wally.toml`**.
