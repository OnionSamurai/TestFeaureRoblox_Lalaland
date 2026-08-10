# Starter Kit

This repo is a **clean, workable default** for new Roblox projects. Game-specific battle/card/summon systems were removed; reusable infrastructure remains under **`vendor/StarterKit/`**.

## Layout

| Tree | Role |
|------|------|
| `vendor/StarterKit/` | Reusable kit (VFX, Status, Live Admin, mocktest, Remotes, kit bootstrap) — **push/pull surface** |
| `src/` | Game layer — `Main`, `ProfileConfig`, future game systems |
| `scripts/kit-bootstrap.ps1` | Stable entry — refresh sync script from remote, then delegate |
| `scripts/template-kit.ps1` | `-Pull` / `-PushBack` sync (self-updates from template tip) |
| `Devlog/Kit/` | Universal guides (sync with `-IncludeMeta`) |
| `Devlog/Product/` | Game diary / TaskNotes / product feature logs (never PushBack) |
| `.cursor/rules/kit/` | Universal Cursor rules (sync with `-IncludeMeta`) |
| `.cursor/rules/product/` | Game-only Cursor rules (never PushBack) |
| `.cursor/skills/kit/` | Universal skills + `_route` (sync with `-IncludeMeta`) |
| `.cursor/skills/product/` | Game-only skills (never PushBack) |

**Folder map:** [[Kit/Feature/StarterKit/Folder-Map]] · always-on rule `.cursor/rules/kit/project-folder-map.mdc`

**New project:** [[Kit/Feature/StarterKit/New-Project]] — clone/adopt checklist (remotes, branding, wally, Rojo, Obsidian, smoke).

**Maketemplate (on-demand):** [[Kit/Feature/StarterKit/Maketemplate]] — say **Maketemplate** / **into template** to build a reusable feature into the kit (code + docs + Rojo; PushBack on confirm).

## Pillars (code under `vendor/StarterKit/`)

### 1. VFX library

```text
Event (server) → PlayVfx remote → VfxDispatchClient → VfxTargetResolver → VfxManager.play(bundleId)
```

| Module | Role |
|--------|------|
| `VfxTargetRef` | Affiliation + anchor contract |
| `VfxTargetResolver` | Ref → world CFrame |
| `TaggedAnchorLookup` | CollectionService tag + EntityId lookup |
| `VfxAnchorConfig` | Tag/attr names — override per game |
| `VfxManager` | Register orchestrators by bundle id |

Deep dive: [[Kit/Feature/VFX/Vfx-Target-Resolution]]

### 2. UI class pipeline

Studio-first workflow — **not** duplicated in code until you build a screen:

- `@ui-class-pipeline` skill
- [[Kit/Tooling/Gui-Scrape-Workflow]]
- Reference kit: `vendor/StarterKit/client/ui/AdminShell/AdminPanelKit.luau`

### 3. Status effects

Generic server-side store (no battle session types):

- `vendor/StarterKit/shared/Status/StatusEffectStore.luau`
- `vendor/StarterKit/shared/Status/StatusTags.luau`

### 4. Central asset IDs

Concept: container id → sub-assets (VFX set, spritesheet, icon). See [[Kit/Sketch/Centralize asset.canvas]].

### 5. Admin + mocktest (every project)

| Surface | Hotkey | Role |
|---------|--------|------|
| **Live Admin** | ] | Production operator panel (`client/ui/LiveAdmin`) |
| **Dev Admin Menu** | G | Mocktest registry + Run (`client_mocktest/admin`, dev Rojo only) |
| **Mocktest pipeline** | — | `MocktestPolicy`, mocktest folders, `@mocktest-feature-mirror` |

Index: [[Kit/Feature/Moocktestlist/Featurelist]]

## Boot order

- **Server:** `Remotes` → `ProfileService.start()` → `LiveAdminBootstrap.start()`
- **Client:** `VfxDispatchClient.start()` → `LiveAdminBoot.start()`
- **Mocktest (dev sync):** `MocktestEntry.server` → `DevAdminMenuNetwork`; `DevAdminMenuBoot.client` (G)

## Bidirectional sync (while developing a game)

One lifecycle — not two products:

1. **Birth** — clone/fork this template → `src/` + `vendor/StarterKit/` ready.
2. **Ongoing** — game code in `src/`; kit improvements in `vendor/StarterKit/`.
3. **Pull** — `.\scripts\template-kit.ps1 -Pull` (refresh script from `template/main` first if needed).
4. **Push project** — `git push origin` — whole game repo (never ambiguous with template).
5. **Push template** — `.\scripts\template-kit.ps1 -PushBack -Topic <name>` → PR on RBXTemplate (kit only).

If the user says only **push**, ask: **push project** or **push template**?

Agent rule: `.cursor/rules/kit/template-kit-sync.mdc`

## Agent manifest

[[Kit/Feature/StarterKit/StarterKit-Manifest]]
