# Input collision check — reference

**Always re-grep before binding.** This snapshot is a convenience index; code wins if it drifts.

---

## Grep cheatsheet

| Surface | Search for |
|---------|------------|
| Keyboard constant | `Enum.KeyCode.<Name>` |
| Dynamic compare | `KeyCode ==`, `KeyCode ~=`, `[Enum.KeyCode.` |
| Proximity prompt | `KeyboardKeyCode`, `GamepadKeyCode` |
| Global listeners | `UserInputService.InputBegan`, `InputEnded` |
| CAS | `ContextActionService`, `BindAction` |
| Mocktest only | path contains `_mocktest` |

**Per-key example** (replace `E`):

```bash
rg "Enum\.KeyCode\.E|KeyCode\.E" src Devlog/Sketch --glob "*.luau"
rg "KeyboardKeyCode|GamepadKeyCode" src --glob "*.luau" -A1
```

---

## Known bindings snapshot (repo)

| Key | Layer | File | Feature / behavior | Context |
|-----|-------|------|-------------------|---------|
| **1** | prod | `src/client/ui/CardHand/HandApp.luau` | Battle spell `spell_claw_strike` | Battle + `monsterPreview`; `gameProcessed` |
| **2** | prod | `HandApp.luau` | Battle spell `spell_frost_bite` | same |
| **3** | prod | `HandApp.luau` | Battle spell `spell_ward_chant` | same |
| **F** | prod | `src/client/bootstrap/SummonSwitchInput.luau` | Cycle summon (roster / loadout) | Global; `gameProcessed`; not 1/2/3 |
| **E** | prod | `src/server/bootstrap/Core/BattleFountain.luau` | Proximity prompt interact | World prompt |
| **E** + **ButtonX** | mocktest server | `src/server_mocktest/summon/MockSummonPickupMocktest.luau` | Mock pickup prompt | Dev |
| **E** + **ButtonX** | mocktest client | `src/client_mocktest/battle/BattleModeHarnessMocktest.client.luau` | Battle harness prompt | Dev |
| **L** | mocktest | `src/client_mocktest/ui/CardHand/CardHandUiPreviewMocktest.luau` | Toggle CardHand UI preview | Dev; ignores `gameProcessed` for toggle |
| **G** | mocktest | `src/client_mocktest/battle/BattleRadiusSpawnMocktest.client.luau` | Trigger radius spawn | Dev |
| **H** | mocktest | `src/client_mocktest/summon/SummonHighlightHoverMocktest.client.luau` | Summon highlight hover | Dev |
| **K** | mocktest | `src/client_mocktest/battle/MockKillActiveSummonSwitchMocktest.client.luau` | Kill active summon test | Dev |
| **Z** / **X** / **C** | mocktest | `src/client_mocktest/battle/DamageNumberKeysMocktest.client.luau` | Damage number spawn demos | Dev |
| **V** | mocktest | `DamageNumberKeysMocktest.client.luau` | Crit wiggle trace toggle | Dev |
| **L** + **1–0** | sketch | `Devlog/Sketch/Animation/LeftHandSword-L-Key-Test.local.luau` | Animation index test | Not shipped |

**Reserved by comment (no binding yet):** overworld direct slot picks on `1`/`2`/`3` — see `SummonSwitchInput.luau` header.

---

## Likely free keys (overworld / new features)

Re-verify with grep before use:

- Letter row: `Q`, `R`, `T`, `Y`, `U`, `I`, `O`, `P` (and shifted symbols if needed)
- `4`–`9`, `0` (not used globally in prod `src/` as of snapshot)
- Function keys `F1`–`F12` (mocktest/sketch only today)

**High contention keys:** `E` (prompts), `F` (summon), `1`–`3` (battle spells), `L` (mocktest preview).

---

## Resolution patterns

| Situation | Pattern |
|-----------|---------|
| Battle-only spell | Gate on `store.getBattleView().monsterPreview` or `battleSessionId` |
| Overworld action | Avoid `1`–`3`; prefer unbound letter; respect `gameProcessedEvent` |
| Dev mocktest | OK to reuse prod keys **only** if documented and mocktest policy-gated; still report overlap |
| World interact | One `KeyboardKeyCode` per nearby prompt family; coordinate server + client prompt modules |
| UI drag | `MouseButton1` / `Touch` inside component — not a global key claim |

---

## After adding a binding

When the user confirms a new prod binding, append one row to the snapshot table above (same turn or via `@update-skills`).
