---
title: "HandApp Temporary Preview Mode"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/card-hand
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
> **Why:** `HandApp` lifecycle.

> [!abstract]- react
> **Why:** React hand shell.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# HandApp Temporary Preview Mode

Purpose: track a temporary UI development mode that allows `CardHand` / `HandApp` to render in normal client flow without entering a live battle session.

## Why this was added

- HandApp UI polish needs faster iteration than full battle entry flow.
- Team needs to preview card layout, HUD chrome, hand spacing, and drag feel in default mode.
- This is intentionally temporary and should be easy to disable or remove.

## Current implementation (temporary)

### 1) Local preview data in HandApp

- File: `src/client/ui/CardHand/HandApp.luau`
- Toggle: `ENABLE_UI_PREVIEW_MODE`
- Behavior:
  - when enabled and no active `battleSessionId`, `HandApp` uses a local preview snapshot
  - fills cards, energy, hp, wheel progress, monster preview, reward preview, and spell cooldowns
  - if a real battle session exists, real store data still wins

### 2) Preview auto-mount in default client startup

- File: `src/client/Main.client.luau`
- Toggle: `ENABLE_CARD_HAND_UI_PREVIEW_AUTOSTART`
- Behavior:
  - when enabled, client startup calls `CardHand.start(nil, { uiPreviewOnly = true })`
  - mounts the `CardHand` ScreenGui outside battle harness

### 3) Bootstrap guard to avoid entering battle server flow

- File: `src/client/bootstrap/CardHand.luau`
- Behavior:
  - if `enterHint.uiPreviewOnly == true`, skip `BattleEnterTest:FireServer(...)`
  - this keeps preview strictly local and non-invasive to live battle session flow

## Usage

Enable both toggles for preview mode:

- `src/client/ui/CardHand/HandApp.luau` -> `ENABLE_UI_PREVIEW_MODE = true`
- `src/client/Main.client.luau` -> `ENABLE_CARD_HAND_UI_PREVIEW_AUTOSTART = true`

Disable both toggles to return to normal behavior.

## Temporary constraints / risks

- Preview data currently lives inside `HandApp`, which mixes dev scaffolding with production UI render logic.
- Startup preview toggle currently lives in `Main.client`, which can be forgotten if not cleaned before release.
- Drag/release during preview can still hit code paths expecting battle remotes; this is acceptable for UI-only iteration but not production.

## Recommended next step (separate component/config)

Move preview plumbing to an isolated dev module so production files stay clean:

1. Create `src/client/ui/CardHand/DevPreview/PreviewConfig.luau`
   - single source of truth:
     - `enabled`
     - `autostart`
     - preview card/hud payload
2. Create `src/client/ui/CardHand/DevPreview/PreviewBattleView.luau`
   - exports `build(baseBattleView)` for fake snapshot generation
3. Keep `HandApp` integration shallow
   - `if PreviewConfig.enabled then battle = PreviewBattleView.build(battle)`
4. Keep bootstrap/startup integration shallow
   - `Main.client` reads `PreviewConfig.autostart`
5. Add release checklist
   - verify `PreviewConfig.enabled == false`
   - verify `PreviewConfig.autostart == false`

This keeps preview development trackable while making cleanup low-risk.

## Cleanup criteria

Remove temporary preview mode when all are true:

- battle-mode entry workflow is stable enough for daily UI iteration
- card/hud visual tuning no longer requires default-mode autostart
- no active dev task depends on fake preview snapshot

When removing:

- delete preview config/module files
- remove preview branches in `HandApp`
- remove preview autostart call in `Main.client`
- remove `uiPreviewOnly` branch in `CardHand` bootstrap
