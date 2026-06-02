---
name: testez-spec
description: >-
  [Luau][Roblox][TestEZ][Lune] Writes TestEZ `.spec.luau` or Lune `test.luau` regression cases per
  Devlog/Feature/Architecture/TestpipeLine.md tiers. Use only when the user asks for a spec/test/regression, reports a
  bug to lock in, or edits Tier A shared logic (RNG, economy, pure `src/shared`). Invocation-only (@testez-spec); never
  add specs for UI, mocktests, or glue without explicit request. NOT for CI setup or Selene.
disable-model-invocation: true
---

# TestEZ / Lune spec writer (opt-in)

## Strict invocation gate (read first)

**Do not follow this skill** unless at least one is true:

1. **User asked** — e.g. “write a spec,” “regression test,” “testez,” “lune test,” `@testez-spec`, or pasted bug repro expecting a test.
2. **Production bug + Tier A target** — user describes broken behavior on pure/shared logic (`src/shared/**` battle math, loot, PRD, etc.) and fixing it; add one regression case.
3. **Tier A feature work** — user is implementing or changing risky shared rules (RNG, weights, economy, state invariants) and expects tests as part of that task.

If this file is in context but **none** of the above apply, **ignore** this skill. Do **not** add `.spec.luau` files “while you’re here” on Tier C (UI, mocktest, VFX, bootstrap).

**Canonical policy:** [Devlog/Feature/Architecture/TestpipeLine.md](../../../Devlog/Feature/Architecture/TestpipeLine.md) — section **When to write a spec**.

---

## Tier quick reference

| Tier | Spec? |
|------|-------|
| **A** — `src/shared` pure logic, RNG, economy, wide reuse | Yes when gate passes |
| **B** — heavy server wiring | Bug-only `it` or test extracted pure helper |
| **C** — UI, mocktest, VFX, glue | No unless user asked |

---

## Workflow

1. **Classify** module path and tier (pipeline doc).
2. **Read** the module under test; note injectable deps (`Random`, datastore interface).
3. **Choose runner**
   - **No `game` / services** → Lune: extend `test.luau` **or** add `ModuleName.spec.luau` + wire into Lune later; load with `@lune/fs` + `@lune/luau` (see pipeline troubleshooting).
   - **Needs ReplicatedStorage tree** → `SiblingModule.spec.luau` next to module under `src/shared/...`; Studio: `src/server/runTests` (`Config.Enabled = true`, optional `Filter` attribute).
4. **Write minimal cases**
   - One **regression** `it` per reported bug (fail before fix, pass after).
   - Happy path + 1–2 edges (empty input, zero count, invalid weight).
   - Name `it` strings like the bug report.
5. **Mock** — pass fake RNG / datastore; module must not call real `DataStoreService` in tests.
6. **Run** — `lune run test` from repo root; if Studio spec, remind user to set `runTests/Config.Enabled = true`.
7. **Do not** expand scope: no spec per function, no Tier C files, no new Devlog unless user asked.

---

## TestEZ spec shape (Studio)

Colocate: `src/shared/Battle/MonsterLootRoll.spec.luau` beside `MonsterLootRoll.luau`.

```lua
-- MonsterLootRoll.spec.luau
return function()
	local MonsterLootRoll = require(script.Parent.MonsterLootRoll)

	describe("MonsterLootRoll", function()
		it("returns no picks when pickCount is 0", function()
			local picks = MonsterLootRoll.rollItemIds({ { itemId = "x", weight = 1 } }, 0, nil)
			expect(#picks).to.equal(0)
		end)
	end)
end
```

TestEZ discovers `*.spec` modules; `runTests` scans `ReplicatedStorage.Shared`.

---

## Lune case shape (CLI)

For small pure modules, adding to `test.luau` is acceptable (existing pattern for `MonsterLootRoll`):

```lua
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local content = fs.readFile(projectRoot .. "/src/shared/Battle/MonsterLootRoll.luau")
local MonsterLootRoll = luau.load(content, { debugName = "MonsterLootRoll" })()

-- mock RNG: object with :NextNumber(min, max)
```

Use `process.exit(1)` on failure. Prefer TestEZ shape when the suite grows.

---

## Bug → spec checklist (ask user if missing)

- **Steps** to reproduce
- **Expected** vs **actual**
- **Module or feature** name
- **Edge inputs** (seed, counts, empty table)

---

## Out of scope

- Enabling CI, GitHub Actions, or Selene
- Converting mocktests to permanent specs
- Writing specs for every file in a PR without user ask or Tier A + gate
- Studio playtests or HUD layout (`roblox-hud-1080p`)

---

## Related

- Pipeline: `Devlog/Feature/Architecture/TestpipeLine.md`
- Studio runner: `src/server/runTests/Main.server.luau`, `Config.luau`
- Lune entry: `test.luau` — `lune run test`
