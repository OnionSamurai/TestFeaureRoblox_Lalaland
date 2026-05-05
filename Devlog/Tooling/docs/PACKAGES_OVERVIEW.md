# Wally Packages Overview

This project uses [Wally](https://github.com/UpliftGames/wally-index) for package management. All packages are listed in `wally.toml` and resolved in `wally.lock`.

---

## Priority packages (always consider first)

**Use these four packages as the default choice whenever they fit the use case:**

| Priority | Package      | Wally name   | Version  | When to use |
|----------|--------------|-------------|----------|-------------|
| **1**    | **Janitor**  | `janitor`   | 1.18.3   | Cleanup: connections, instances, threads, promises. **Always consider Janitor** to prevent memory leaks and for lifecycle cleanup. |
| **2**    | **Charm**    | `charm`     | 0.10.0   | Atomic state: atoms, selectors, effects, computed. Use for **client/server state** instead of ad‑hoc variables. |
| **3**    | **Sift**     | `sift`      | 0.0.9    | **Set operations**: unique collections, merge, filter, intersection, difference. Use for lists of unique items (e.g. tags, IDs, flags). |
| **4**    | **Signal Plus** | `signalplus` | 3.5.0 | **Events/signals**: custom events, one-shot, wait. Prefer over raw RBXScriptConnection when you need a signal object. |

### Project rule

- **Janitor**: Use whenever you create connections, spawn threads, create instances, or hold promises that should be cancelled on destroy/unmount.
- **Charm**: Use for shared or local state (UI, game state) instead of loose `local` state when multiple listeners or components need it.
- **Sift**: Use for any “set of unique values” (player IDs, equipped items, active buffs, etc.) instead of manual table checks.
- **Signal Plus**: Use for custom events and decoupled communication; clean up via Janitor (`janitor:Add(connection, "Disconnect")`).

See [CONVENTIONS.md](CONVENTIONS.md) for a short summary and individual docs in this folder for API and examples.

---

## All installed packages

### Shared dependencies (client + server)

| Package        | Wally name     | Version | Doc |
|----------------|----------------|---------|-----|
| Janitor        | `janitor`      | 1.18.3  | [janitor.md](janitor.md) |
| Charm          | `charm`        | 0.10.0  | [charm.md](charm.md) |
| Sift           | `sift`         | 0.0.9   | [sift.md](sift.md) |
| Signal Plus    | `signalplus`  | 3.5.0   | [signalplus.md](signalplus.md) |
| Promise        | `promise`      | 4.0.0   | [promise.md](promise.md) |
| FastCast Redux | `fastcastredux` | 13.2.1 | [fastcastredux.md](fastcastredux.md) |
| Flipper        | `flipper`      | 2.0.0   | [flipper.md](flipper.md) |
| React          | `react`        | 17.2.1  | [react.md](react.md) |
| React Roblox   | `reactroblox`  | 17.2.1  | [react.md](react.md) |
| React Flipper  | `reactflipper` | 2.1.5   | [react.md](react.md) |
| Networker      | `networker`    | 4.1.8   | [networker.md](networker.md) |
| Ripple         | `ripple`       | 0.9.3   | [ripple.md](ripple.md) |

### Server-only dependencies

| Package       | Wally name       | Version | Doc |
|---------------|------------------|---------|-----|
| ProfileService | `profileservice` | 1.1.0   | [profileservice.md](profileservice.md) |

---

## Requiring packages (Rojo / Wally)

Packages are under `Packages` (and server-only under `ServerPackages`). Require by the name used in `wally.toml`:

```lua
-- Shared (ReplicatedStorage or any script that has access to Packages)
local Janitor = require(path.to.Packages.janitor)
local Charm = require(path.to.Packages.charm)
local Sift = require(path.to.Packages.sift)
local SignalPlus = require(path.to.Packages.signalplus)
```

Your Rojo project must map `Packages` (and `ServerPackages` if used) into the DataModel so these paths exist at runtime.

---

## Relation to feature devlog

Game-feature design notes live under **`Feature/`**. When a note describes implementation that depends on these libraries, add the **Wally short names** to YAML **`packages`** in frontmatter and link this overview — see **`[[Guideline/Feature-Package-Devlog-Organization]]`** (vault root `Devlog/`).

---

## Cursor: `wally-packages-docs` skill

For implementation help that should follow this folder’s APIs and priorities, use the Cursor skill **`wally-packages-docs`** — **`.cursor/skills/wally-packages-docs/SKILL.md`**. It instructs agents to read **`PACKAGES_OVERVIEW`**, **`CONVENTIONS`**, and the relevant per-package `*.md` here before suggesting `require` usage.
