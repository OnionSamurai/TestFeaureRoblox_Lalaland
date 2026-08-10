---
title: "Maketemplate — build a feature into the kit"
date: 2026-08-01
feature_area: starter-kit
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
aliases:
  - Maketemplate
related:
  - "[[Kit/Feature/StarterKit/README]]"
  - "[[Kit/Feature/StarterKit/Folder-Map]]"
  - "[[Kit/Feature/StarterKit/StarterKit-Manifest]]"
---

# Maketemplate

On-demand agent playbook (not always-on). Triggers when the user says **Maketemplate**, **into template**, **add this to the kit**, or **build this feature for the template**.

> [!note] Token policy
> Keep the thin always-on map (`.cursor/rules/kit/project-folder-map.mdc`). Load this full checklist **only** when Maketemplate is requested.

## Agent steps

### 1. Frame

- Restate the feature in one line.
- Confirm it is **kit-reusable** (not one-game battle/cards/economy). Ask once if unclear.

### 2. Sort placement

| Kind | Put it… |
|------|---------|
| Luau kit code | `vendor/StarterKit/{shared\|client\|server\|client_mocktest\|server_mocktest}/…` |
| Universal docs | `Devlog/Kit/Feature/<Name>/` (README + short design as needed) |
| Game-only glue | `src/` or `Devlog/Product/` — **not** exported as kit |

See [[Kit/Feature/StarterKit/Folder-Map]].

### 3. Implement kit surface

- Add/edit modules under the vendor paths chosen above.
- Follow kit patterns (Janitor, shared vs server, mocktest layers when relevant).
- Do **not** leave the reusable core under `src/` “for later.”

### 4. Wire Rojo (if new top-level folders)

- Update `default.project.json` and `production.project.json` in the same pass.
- Preserve Studio require names (`Shared.x`, `Client.x`, …). Production still omits Mocktest trees.

### 5. Docs + discovery

- Write/update `Devlog/Kit/Feature/<Name>/` notes.
- If it is a new pillar: update [[Kit/Feature/StarterKit/StarterKit-Manifest]] `src_roots` / body and [[Kit/Feature/StarterKit/Folder-Map]] if needed.
- Cite matching skills (`@vfx-orchestrator-wiring`, `@mocktest-feature-mirror`, …) when relevant.

### 6. Verify

- Smoke `rojo build` when code or Rojo maps changed.
- Reply with a short list: **code** / **docs** / **Rojo** files touched.

### 7. Sync (only on confirm or explicit ask)

```powershell
.\scripts\template-kit.ps1 -PushBack -Topic <short-name>
.\scripts\template-kit.ps1 -PushBack -Topic <short-name> -IncludeMeta   # if Kit docs changed
```

Then open a PR into RBXTemplate `main`. That is **push template**, not **push project** (`git push origin`).

Do **not** push the game’s whole `main` to the template remote.

## Will not do

- Dump the feature into `src/` as “good enough” for the kit.
- Treat `Devlog/Product/` as template docs.
- `git push template` of Ease/game `main`.
- Force-include game branding (`ProfileConfig` store names, project `name`, game README).

## Related always-on (thin)

- `.cursor/rules/kit/project-folder-map.mdc` — which folder is which
- `.cursor/rules/kit/template-kit-sync.mdc` — Pull / PushBack phrases
- `.cursor/rules/product/` — game-only rules (never sync)
- `.cursor/skills/kit/` — universal skills (sync with `-IncludeMeta`)
- `.cursor/skills/product/` — game-only skills (never sync)
