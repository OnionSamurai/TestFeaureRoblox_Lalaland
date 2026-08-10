---
title: "Test Pipeline — Mocking + CI/CD Master Roadmap"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/test
packages:
  - testez
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
---
## Packages in use

> [!abstract]- testez
> **Why:** **`server/runTests`** uses TestEZ.

Index: **`[[Kit/Feature/Game-Features-Package-Map]]`**

# Test Pipeline — Mocking + CI/CD Master Roadmap

Master roadmap from the first line of code to the final live update. Combines **Mocking** (testing strategy) with **CI/CD** (delivery strategy) to keep up with bug patches in 2026.

---

## Overview

| Phase | Name | Purpose |
|-------|------|---------|
| 1 | Local Development (Inner Loop) | Speed and logic — catch 90% of bugs before server |
| 2 | Version Control (Gatekeeper) | Prepare and share code via PR |
| 3 | Continuous Integration (Cloud Trial) | Automated "clean room" testing |
| 4 | Continuous Deployment (Delivery) | Push certified code to players |

---

## When to write a spec (decision guide)

> **Default:** No spec is required for every module. Specs are **opt-in** except where this guide says **must**.

### Policy (one sentence)

Write a **`.spec.luau`** (or a **Lune case** in `test.luau`) only when **you ask**, when a **production bug** needs a regression lock, or when the code is **Tier A** below.

Do **not** add specs proactively for UI glue, mocktests, or “every new file.”

### Tier A — spec expected (important logic)

| Signal | Examples in this repo |
|--------|------------------------|
| Pure/shared logic, no `game` | `src/shared/Battle/MonsterLootRoll.luau`, loot rolls, PRD, parsers |
| Math / economy / combat rules | Damage formulas, card costs, drop tables, cooldown math |
| RNG or weighted choice | Anything with `Random`, weights, loot, gacha |
| State machines / invariants | Turn order, buff stacking rules, “can’t equip twice” |
| Wide reuse | Modules under `src/shared/**` consumed by server + client |
| Persistence shape | Serializers, profile merge rules (mock DataStore in test) |

**Runner:** Prefer **Lune** (`lune run test`) when the module has **no Roblox services**. Use **Studio TestEZ** (`src/server/runTests`, `Config.Enabled = true`) when the spec needs `ReplicatedStorage` layout or Roblox types—but keep assertions in **pure helpers** when possible.

### Tier B — spec optional (mock-heavy)

| Signal | Prefer instead |
|--------|----------------|
| Server orchestration wiring many services | Thin tests on extracted pure functions; Studio play for the rest |
| One-off fixes in a large file | Regression `it` for the bug only, not full file coverage |

### Tier C — no spec (unless you ask)

| Signal | Why skip |
|--------|----------|
| Client UI layout / React / Flipper visuals | Playtest + `roblox-hud-1080p` skill; little value in TestEZ |
| `*_mocktest` / `Mocktest/**` | Temporary; not production regression targets |
| Thin `require` re-exports, bootstrap, `Main.server` | Tests the framework, not your design |
| VFX, animations, camera feel | Studio QA / staging |
| Config tables with no logic | Data-only; test the code that *reads* config |

### Mandatory spec triggers

| Trigger | Action |
|---------|--------|
| **You ask** | Write or extend spec / Lune case (see `@testez-spec` skill) |
| **Bug reached players** | One regression `it` (or Lune assert) that fails before fix, passes after |
| **New/changed Tier A logic** | Happy path + 1–2 edges + regression if fixing a bug |
| **PR / CI** | Only specs that already exist or you added must pass (`lune run test`) |

### Quick decision flow

```mermaid
flowchart TD
  A[Change or bug] --> B{User asked for spec?}
  B -->|yes| W[Write spec / Lune case]
  B -->|no| C{Production bug?}
  C -->|yes| W
  C -->|no| D{Tier A pure logic?}
  D -->|yes| E{New rules or risky change?}
  E -->|yes| W
  E -->|no| S[Skip spec; LSP + playtest]
  D -->|no| F{Tier C UI / mocktest / glue?}
  F -->|yes| S
  F -->|no| G[Tier B: extract pure helper OR bug-only it]
```

### Lune vs TestEZ spec — same purpose, different runner

| Artifact | Role |
|----------|------|
| **`ModuleName.spec.luau`** | TestEZ: `describe` / `it` / `expect`; discovered under `Shared` in Studio |
| **`test.luau` cases** | Lune entry: load `.luau` via `@lune/luau`, plain asserts OK for small pure modules |
| **Mock module** | Injected dependency so Lune never needs `game` |

Not every Tier A file needs **both** Lune and Studio—pick one runner that can load the module without Roblox.

### Agent / Cursor

Use the project skill **`testez-spec`** (`.cursor/skills/kit/coding-practice/testez-spec/SKILL.md`) when writing specs. It is **invocation-only** unless you asked for a spec or the target is **Tier A** per this section.

---

## Phase 1: Local Development (The Inner Loop)

Work entirely in VS Code. This is where you catch most bugs.

### 1.1 Dependency Injection (Setup)

Write your feature module to **accept dependencies as arguments**.

- **Bad:** `DataStoreService:GetDataStore()` inside the module
- **Good:** Module receives a `Database` object as a parameter

```lua
-- InventoryService accepts a "Database" object
function InventoryService.new(database)
    return {
        add = function(self, item)
            database:SetAsync("inventory", items)
        end
    }
end
```

### 1.2 Create the Mock

Write a "fake" version of the dependency.

```lua
-- MockDataStore.lua
local MockDataStore = {}
local data = {} -- Temporary storage in RAM

function MockDataStore:GetAsync(key)
    return data[key]
end

function MockDataStore:SetAsync(key, value)
    data[key] = value
end

return MockDataStore
```

### 1.3 The TestEZ Spec

Write your `.spec.lua` file. Inject the Mock into the feature.

```lua
-- Inventory.spec.lua
local TestEZ = require(Packages.testez)
local MockDataStore = require(path.to.MockDataStore)
local Inventory = require(path.to.Inventory)

return function()
    describe("Inventory", function()
        it("should be empty when Mock returns no data", function()
            local mock = MockDataStore.new()
            local inventory = Inventory.new(mock)
            expect(inventory:GetItems()).to.equal({})
        end)
    end)
end
```

### 1.4 Lune Lightning Run

```bash
lune run test
```

- **Green** — Math and logic are solid
- **Red** — Fix before pushing

---

## Phase 2: Version Control (The Gatekeeper)

Once local tests pass, prepare to share.

| Step | Command / Action |
|------|------------------|
| Commit | `git commit -m "Fix: inventory item duplication bug"` |
| Push | Push to a **feature branch**, never directly to `main` |
| PR | Open a Pull Request — triggers GitHub Actions |

---

## Phase 3: Continuous Integration (The Cloud Trial)

GitHub Actions runs the same tests in a fresh environment.

| Step | What Happens |
|------|--------------|
| Trigger | PR opened |
| Runner | Fresh Linux server spins up |
| Tests | `lune run test` runs again |
| Mocks | No real Roblox servers needed — Mocks provide data |
| Lint | Code style and patterns checked |
| Coverage | How much of new code is actually tested |

| Result | Meaning |
|-------|---------|
| **Red X** | PR blocked — cannot merge |
| **Green Checkmark** | Code is "certified" — safe to merge |

---

## Phase 4: Continuous Deployment (The Delivery)

Code is certified. Time to push to players.

| Step | Tool | Action |
|------|------|--------|
| Merge | GitHub | Click "Merge" — triggers deployment pipeline |
| Build | Rojo | Compile `src/` into `.rbxl` file |
| Staging | Roblox Open Cloud | Upload to Private Testing Place |
| QA | Human | 2 minutes — check subtle bugs (animations, UI feel) |
| Production | Pipeline | Push to Live Game |
| Soft Restart | Roblox | Servers detect update; players migrate seamlessly |

---

## Mocking Deep Dive

### Why You MUST Mock

| Problem | Solution |
|---------|----------|
| Lune has no Roblox Engine | Mock replaces `game`, DataStore, etc. |
| Real DataStore is slow (seconds) | Mock uses RAM (microseconds) |
| Real services can fail (502) | Mock never fails unless you tell it to |
| Hard to test error paths | Mock can simulate failures on demand |

### Two Mocking Methods

**Method A: Manual Mocks (Simple)** — A table that mimics the real API.

**Method B: Dependency Injection (Professional)** — The Gold Standard. Pass the real service in game, pass the Mock in tests.

### The Golden Rule of Mocking

> **Your code shouldn't know it's being lied to.**

If the code thinks it's talking to a real DataStore but it's actually talking to your Mock, your test is perfect.

### Mocking Best Practices

1. **Keep Mocks Simple** — Only mock the functions your code actually uses (e.g., `GetAsync`, `SetAsync`).
2. **Use Spies** — Assert how many times a function was called.
3. **Mock Time** — If a feature waits 5 minutes, mock `task.wait` so tests run instantly.

---

## The Regression Safety Net

**If a bug ever makes it through to players:**

1. Immediately write a new Mock and Test for that specific bug.
2. Fix the code until the test passes.
3. CI/CD will **never let that bug back in** again.

---

## Step-by-Step Summary Table

| Step | Location | Tool | Purpose |
|------|-----------|------|---------|
| 1 | VS Code | Luau | Create the feature (with DI) |
| 2 | VS Code | Luau | Create the Mock |
| 3 | VS Code | TestEZ | Write `.spec.lua` |
| 4 | VS Code | Lune | `lune run test` — instant confirmation |
| 5 | GitHub | Git | Commit, push, open PR |
| 6 | GitHub | GitHub Actions | Automated "clean room" testing |
| 7 | Roblox | Staging Place | Human check for subtle bugs |
| 8 | Roblox | Production Place | Final patch goes live |

---

## Lune + TestEZ Combo (Quick Reference)

| Component | Role |
|-----------|------|
| **TestEZ** | The inspector — provides `describe`, `it`, `expect` |
| **Lune** | The kitchen — runs Luau outside Roblox |
| **Mock** | The stunt double — replaces expensive/dangerous dependencies |

**Workflow:** Write spec → `lune run test` → Green = logic solid.

---

## Key Takeaways

- **Spec policy** — Default **no** spec per file; **must** for user request, production regressions, and **Tier A** logic (see [When to write a spec](#when-to-write-a-spec-decision-guide)).
- **DI + Mock** — Enables fast, reliable tests without Roblox.
- **Inner Loop** — Catch 90% of bugs locally before any server.
- **CI** — Don't trust "it works on my machine" — run tests in the cloud.
- **CD** — Merge → Build → Staging → QA → Production.
- **Regression** — Every production bug gets a test so it never returns.
- **Cursor** — `@testez-spec` when you want an agent-written spec; agent must not spam specs on Tier C work.

---

## Troubleshooting: `lune run test`

### Problem 1: "lune is not recognized"

**Symptom:** `lune run test` fails with "command not found" or "term 'lune' is not recognized".

**Cause:** Lune is a **CLI tool** installed by **Rokit**, not Wally. It must be installed and in your PATH. Rokit lists Lune in `rokit.toml` but does not install it until you run `rokit install` and approve the trust prompt.

**Solution:**

```bash
cd <project-root>
rokit install
```

When prompted to trust `lune-org/lune`, approve it. Rokit installs tools to `~/.rokit/bin/`. Ensure that folder is in your PATH (Rokit's `self-install` usually adds it).

**Verify:** `rokit system-info` should show `lune.exe` under Links. If not, Lune was never installed — run `rokit install` again and approve.

---

### Problem 2: "attempt to call a nil value" at loadfile/load line

**Symptom:** `lune run test` fails with `test:22: attempt to call a nil value` (or similar).

**Cause:** Lune does not use the standard Lua `loadfile()` or `load()`. The global `load` may be nil in Lune's environment. Using `loadfile(path)()` or `load(content)()` fails because one of those returns nil.

**Solution:** Use Lune's `@lune/luau` and `@lune/fs`:

```lua
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local content = fs.readFile(jumpCoinPath)
local chunk = luau.load(content, { debugName = "JumpCoin" })
local JumpCoin = chunk()
```

This is the correct Lune API for loading and executing code from a file.

---

### Problem 3: "GetStateChangedSignal is not a valid member of Humanoid"

**Symptom:** Error when character loads: `GetStateChangedSignal is not a valid member of Humanoid "Workspace.CharacterName.Humanoid"`.

**Cause:** `GetStateChangedSignal()` may not exist on all Humanoid instances (e.g. custom rigs, older Studio). The standard event is `StateChanged`.

**Solution:** Use `humanoid.StateChanged` instead of `humanoid:GetStateChangedSignal()`:

```lua
humanoid.StateChanged:Connect(function(_oldState, newState)
    -- ...
end)
```

---

### Problem 4: "Requested module was required recursively" in Roblox Studio

**Symptom:** When running the game in Studio, error: `Requested module was required recursively` at `ReplicatedStorage.Shared.JumpCoin`, Line 1.

**Cause:** A circular require. The `init.luau` did `return require(script.Parent.JumpCoin)`. Depending on Rojo's sync, `script.Parent` can be `Shared` (not the JumpCoin folder), so `script.Parent.JumpCoin` points to the same module being loaded — recursion.

**Solution:** Put the module logic directly in `init.luau` instead of a separate `JumpCoin.luau`. Remove the extra `require` so the init returns the module table itself. Update the spec to `require(script.Parent)` (the folder's default = init).

---

### Quick Reference: Wally vs Rokit

| Tool | Manager | Purpose |
|------|---------|---------|
| **Lune** | Rokit | CLI to run `lune run test` in terminal |
| **TestEZ** | Wally | Library you `require()` in Roblox scripts |
| **Rojo, Wally** | Rokit | CLI tools |

---

## Linting: Selene not used (project decision)

**This project does not use Selene** as part of the standard workflow.

| Approach | Status |
|----------|--------|
| **Cursor / VS Code Luau extension (LSP)** | Primary static checks while editing (types, undefined names, etc.) |
| **Selene CLI** (`selene src`) | **Not used** — no root `selene.toml` for `src/`, no CI lint step |
| **StyLua** | Optional formatter via Rokit; not a lint gate |

**Why:** Selene overlaps with the IDE checker. Pre-run quality gates for this repo are **`lune run test`** (pure logic) and **TestEZ in Studio** (`runTests` when `Config.Enabled`), plus manual play / staging — not a second CLI linter.

`selene` remains listed in `rokit.toml` only as an available tool; do not add Selene to PR checklists or CI unless this decision is explicitly reversed.
