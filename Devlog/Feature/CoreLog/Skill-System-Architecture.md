---
title: "Skill System Architecture (Stitched Flow)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
  - game/vfx-client
packages:
  - janitor
  - react
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Skill/VFX client wiring.

> [!abstract]- react
> **Why:** Battle chrome.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Skill System Architecture (Stitched Flow)

> **Agents:** `@skill-effect-pipeline` — card → effects → StateManager → VFX bridge.

Purpose: keep card/skill gameplay scalable by separating effect composition, authoritative state mutation, and VFX orchestration.

## End-to-End flow

1. Client UI (`HandApp`) fires `BattlePlayCard`.
2. Server `BattleNetwork` validates request and calls `BattleSession:tryPlayCard`.
3. `BattleSession` resolves `cardDef` and routes skill-like cards to `SkillManager`.
4. `SkillManager` normalizes card effects and calls `SkillExecutor`.
5. `SkillExecutor` runs each effect via `EffectRegistry` handlers.
6. Effect handlers mutate authoritative state only through `StateManager`.
7. Effect handlers can emit VFX intents (`play_vfx` effect).
8. `SkillManager` forwards VFX intents through `BattlePlayVfx`.
9. Client bridge listens `BattlePlayVfx` and calls `VfxManager.play(...)`.
10. `TaggedVfxOrchestrator` optionally fans out to trail orchestrator, which uses `TrailDirector`.

## Folder responsibilities

- `src/server/Battle/BattleSession.luau`
  - card play validation, energy/hand lifecycle, delegates skill cards to `SkillManager`.

- `src/server/Battle/SkillManager.luau`
  - entry seam for card skills.
  - supports both new `effects = { ... }` cards and legacy heal fields.

- `src/server/Battle/SkillSystem/SkillExecutor.luau`
  - executes effect specs in order and collects emitted VFX events.

- `src/server/Battle/SkillSystem/EffectRegistry.luau`
  - maps `effect.type` to reusable effect modules.

- `src/server/Battle/SkillSystem/Effects/*.luau`
  - reusable component actions:
    - `heal_flat`
    - `heal_missing_pct`
    - `cure_debuff`
    - `play_vfx`

- `src/server/Battle/StateManager.luau`
  - authoritative state mutations used by effects.
  - current APIs: apply heal, query missing HP, clear debuffs.

- `src/client/ui/CardHand/BattleSkillVfxClient.luau`
  - receives server VFX payload and dispatches to `VfxManager`.

- `src/shared/vfx/VFXcontroller/*`
  - orchestrators and `VfxManager` registry/dispatch.

## Card data format (recommended)

Use composable effects:

```lua
return {
	id = "mock_heal",
	cost = 1,
	label = "Heal",
	effects = {
		{ type = "heal_flat", amount = 18 },
		{
			type = "play_vfx",
			targetType = "self",
			vfxSetId = "TaggedVfxOrchestrator",
			sourcePath = "VFXasset/VFXset/Skills/Heal",
			includeTrail = true,
		},
	},
}
```

Legacy cards with `healAmount` fields remain supported by `SkillManager` fallback normalization.

## Why this structure

- Reusable effects are isolated modules.
- State authority remains centralized in `StateManager`.
- UI/network/VFX stay decoupled from core gameplay logic.
- New skill cards become mostly data work instead of new bespoke scripts.
