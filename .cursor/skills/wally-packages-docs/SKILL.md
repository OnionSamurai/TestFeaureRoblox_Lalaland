---
name: wally-packages-docs
description: >-
  [Luau][Roblox][Packages] Aligns `require(Packages.*)` guidance with `Devlog/Tooling/docs/**` before recommending
  Janitor, Charm, Signal Plus, Networker, React stacks, etc. Use when editing `src/**/*.luau`, discussing Wally deps,
  or refactoring toward repo conventions. NOT for Obsidian vault docs—use obsidian-* skills. NOT for proposing new
  unpublished packages unless the user requests dependency changes.
---

# Wally packages — consult Devlog docs first

Before suggesting **`require(Packages.*)`** patterns, API calls, or alternatives to stock Roblox APIs, **align with the project’s documented stack** in **`Devlog/Tooling/docs/`**.

Primary entry points (read in order when scope is unclear):

1. **`Devlog/Tooling/docs/PACKAGES_OVERVIEW.md`** — full inventory, versions, priority table.
2. **`Devlog/Tooling/docs/CONVENTIONS.md`** — **priority four**: Janitor → Charm → Sift → Signal Plus (when each wins).
3. **Per-package file** for anything you touch in code (API surface, examples, naming).

---

## Priority stack (always weigh first)

| Need | Package (Wally key) | Doc |
|------|---------------------|-----|
| Lifecycle cleanup (connections, threads, instances, promises) | `janitor` | `Devlog/Tooling/docs/janitor.md` |
| Shared / reactive state | `charm` | `Devlog/Tooling/docs/charm.md` |
| Unique sets, merge/filter sets of IDs | `sift` | `Devlog/Tooling/docs/sift.md` |
| Custom signals / decoupled events | `signalplus` | `Devlog/Tooling/docs/signalplus.md` |

Do **not** jump to ad-hoc globals or raw connections without checking whether these fit; **cite** the relevant doc section when the user asks *why*.

---

## Other installed packages — open the matching doc

Use **`PACKAGES_OVERVIEW.md`** table “All installed packages”, then open:

| Topic area | Doc |
|------------|-----|
| Async / deferred work | `promise.md` |
| Typing / RPC-style remotes | `networker.md` |
| UI (React / react-roblox / flipper) | `react.md` (covers related) |
| Motion / springs | `flipper.md`, `ripple.md` |
| Projectiles / casts | `fastcastredux.md` |
| Server persistence / profiles | `profileservice.md` (server) |
| Platform limits (DataStore, etc.) | `Roblox-Platform-Storage-Limits.md` |

If the task touches **more than one** package (e.g. Charm + Janitor + Signal Plus), **read each relevant doc** or attach them with `@` in Cursor so API advice stays consistent.

---

## Workflow (agent)

1. **Classify** the task: cleanup? state? networking? UI? persistence?
2. **Map** to packages using **CONVENTIONS** + **PACKAGES_OVERVIEW**.
3. **Read** the specific `*.md` files for those packages (full path under `Devlog/Tooling/docs/`).
4. **Recommend** `require` paths consistent with **`wally.toml`** names (`Packages.<name>` / `ServerPackages.<name>`).
5. **Cross-check** `default.project.json` / Rojo only if the user’s issue is “module not found” — not for pure API choice.

---

## Obsidian vault paths (same content)

From vault root **`Devlog/`**, wikilinks: **`[[Tooling/docs/PACKAGES_OVERVIEW]]`**, **`[[Tooling/docs/CONVENTIONS]]`**, **`[[Tooling/docs/janitor]]`**, etc.

---

## Out of scope

- **Replacing** these docs from memory when versions change — treat **`PACKAGES_OVERVIEW`** as version source.
- **Adding new Wally deps** without user request — suggest only from documented set unless they ask to extend `wally.toml`.
