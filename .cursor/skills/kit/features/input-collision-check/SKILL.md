---
name: input-collision-check
description: >-
  [Luau][Roblox][Input] Audits keyboard, gamepad, mouse, touch, and ProximityPrompt bindings before
  assigning or changing controls — grep the repo, list every feature that already uses the requested
  input, flag conflicts, and propose resolution. Use when the user mentions bind a key, hotkey, input
  detection, use KeyCode, gamepad button, prompt key, or "use this input"; BEFORE implementing any
  new UserInputService / ContextActionService / ProximityPrompt key. NOT for UI-only click handlers
  inside a single ScreenGui with no global key claim.
disable-model-invocation: true
---

# Input collision check

**No central input registry exists** — bindings live in individual modules. Before binding or changing any input, **search the repo** and report who already owns it.

Pair with `@mocktest-feature-mirror` when the new binding is mocktest-only.

---

## Invocation gate

**Run this skill first** when the user asks to:

- bind / use / listen for a **keyboard key** (`Enum.KeyCode.*`)
- set **gamepad** keys (`GamepadKeyCode`, `ButtonX`, etc.)
- add a **global** `UserInputService` or `ContextActionService` listener
- set `ProximityPrompt.KeyboardKeyCode` / `GamepadKeyCode`
- reassign an existing hotkey

**Skip** when the input is purely local UI (e.g. one `TextButton` `Activated` with no `KeyCode` claim).

---

## Workflow (mandatory order)

```
Input audit progress:
- [ ] 1. Parse requested input(s)
- [ ] 2. Repo search (all binding surfaces)
- [ ] 3. Collision report
- [ ] 4. Resolution (user choice)
- [ ] 5. Implement only after clearance
```

### 1. Parse requested input(s)

Extract every input the user named:

| Kind | Examples |
|------|----------|
| Keyboard | `E`, `F`, `1`–`3`, `L` |
| Gamepad | `ButtonX`, `ButtonY` |
| Mouse / touch | `MouseButton1`, `Touch` (only if globally hooked) |
| Proximity prompt | `KeyboardKeyCode` + `GamepadKeyCode` pair |

Normalize to `Enum.KeyCode.*` names for search.

### 2. Repo search

Run **live grep** — do not rely only on [reference.md](reference.md) snapshot.

**Primary patterns** (run for each requested key):

```text
Enum.KeyCode.<Name>
KeyboardKeyCode
GamepadKeyCode
KeyCode == 
KeyCode ~=
```

**Scopes:**

```text
src/client/          -- production client (highest conflict risk)
src/server/          -- ProximityPrompt / server-side prompts
src/client_mocktest/ -- dev hotkeys (conflict in Studio when policy on)
src/server_mocktest/
Devlog/Sketch/       -- scratch scripts (note, usually not shipped)
```

Also grep: `UserInputService.InputBegan`, `ContextActionService:BindAction`, `ProximityPrompt`.

Read each hit file enough to capture: **feature**, **context gate** (battle-only, `gameProcessedEvent`, textbox focus), **layer** (prod vs mocktest).

### 3. Collision report

Present **before** writing binding code:

```markdown
## Input collision report — `<KeyCode.Name>`

**Requested use:** …

| Layer | File | Feature | Behavior | Context gate |
|-------|------|---------|----------|--------------|
| prod client | … | … | … | battle-only / always / gameProcessed |

**Conflicts:** none | soft (context-separated) | hard (same context, both fire)

**Mocktest overlap:** … (Studio-only; note if same key as prod)

**Recommendation:** free / reuse with gate / pick alternate key / user must confirm override
```

**Conflict severity:**

- **Hard** — same key, same context (both overworld, both ignore `gameProcessedEvent`, both battle HUD).
- **Soft** — different context (battle vs overworld), or one uses `gameProcessedEvent` and the other is dev-only mocktest.
- **Prompt pair** — `E` + `ButtonX` often shared across fountains/pickups; treat as one binding family.

### 4. Resolution (user choice)

Do **not** implement until one of:

1. **Free key** — no prod conflict; proceed.
2. **Context gate** — document why overlap is safe (e.g. spell keys only when `monsterPreview` set).
3. **Alternate key** — propose unused keys from reference free-list; user picks.
4. **Explicit override** — user accepts hard conflict (rare; comment in code why).

If changing an existing binding, list **all consumers** that must move together.

### 5. Implement

When implementing:

- Prefer **one module per global key family** (see `SummonSwitchInput.luau` pattern) over scattering `InputBegan` in UI.
- Respect existing comments that **reserve** keys (e.g. `SummonSwitchInput` — do not bind `1`/`2`/`3` globally).
- Use **Janitor** for connections (`@janitor-cleanup` rule).
- Add a one-line file header comment: `Key <X>: <behavior> (<prod|mocktest>, <context>)`.
- After merge, add or update the key row in [reference.md](reference.md) **only if** user asked to refresh the snapshot.

---

## Output (minimum)

Always return the **collision report** table. If implementing in the same turn, report first, then code only if resolution is clear.

---

## Guardrails

- Mocktest keys still appear in the report — they fire in dev and can confuse testing.
- `ProximityPrompt` keys are **shared world UI** — multiple prompts on `E` is a hard conflict unless exclusivity is guaranteed.
- Number row `1`–`3`: **battle spell hotkeys** in `HandApp.luau`; avoid new global overworld bindings on those keys.
- `F`: **summon cycle** in `SummonSwitchInput.luau`.
- `L`: **CardHand UI preview** mocktest toggle — prod feature must not steal without relocating mocktest.

## Additional resources

- Grep cheatsheet + binding snapshot: [reference.md](reference.md)
