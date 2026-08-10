---
title: "New project bootstrap — from RBXTemplate"
date: 2026-08-01
feature_area: starter-kit
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
aliases:
  - New-Project
related:
  - "[[Kit/Feature/StarterKit/README]]"
  - "[[Kit/Feature/StarterKit/Folder-Map]]"
  - "[[Kit/Feature/StarterKit/Maketemplate]]"
---

# New project bootstrap

Checklist to turn **RBXTemplate** into a working **new game** (or adopt the kit into an empty folder). After this, day-to-day kit updates use **Pull** — see [[Kit/Feature/StarterKit/Folder-Map]].

> [!tip] Two paths
> **A — Birth (recommended):** clone/fork the whole template → rename remotes/branding → run.  
> **B — Adopt:** existing empty/game repo → add `template` remote → Pull vendor (+ meta) → copy Rojo maps / Main if missing.

---

## Path A — Clone as a new game

### 1. Clone

```bash
git clone https://github.com/OnionSamurai/RBXTemplate.git MyNewGame
cd MyNewGame
```

You already have `src/`, `vendor/StarterKit/`, `Devlog/`, `scripts/template-kit.ps1`.

### 2. Remotes (keep template for Pull / PushBack)

```bash
# Point origin at YOUR game repo (create empty repo on GitHub first)
git remote rename origin template-upstream   # optional: keep old name
git remote add origin https://github.com/<you>/<MyNewGame>.git
git remote add template https://github.com/OnionSamurai/RBXTemplate.git
git remote set-url --push template DISABLED
git push -u origin main
```

If you kept `origin` as RBXTemplate by mistake, fix it before pushing game work.

| Remote | Should be | Day-to-day push |
|--------|-----------|-----------------|
| `origin` | Your game (Ease, MyNewGame, …) | **Push project** — `git push origin` |
| `template` | `RBXTemplate` — **fetch only** (push URL `DISABLED`) | **Push template** — script `-PushBack` only (never `git push template main`) |

Bare **push** → ask: project or template? (see `.cursor/rules/kit/template-kit-sync.mdc`)

### 3. Brand the game (do not PushBack these)

| File | Change |
|------|--------|
| `default.project.json` | `"name": "<YourGame>"` |
| `production.project.json` | `"name": "<YourGame>_Production"` |
| `wally.toml` | `[package] name = "<you>/<your-game>"` |
| `src/server/config/ProfileConfig.luau` | `StoreName` → e.g. `"<YourGame>_PlayerData_DEV"` / `"<YourGame>_PlayerData"` |
| Root `README.md` | Your game title / one-liner (optional) |

Kit code under `vendor/StarterKit/` stays generic.

### 4. Install packages + Rojo

```bash
wally install
rojo serve default.project.json
```

Connect Studio to the Rojo serve session (or `rojo build -o MyNewGame.rbxlx` then open the place).

### 5. Obsidian

- Open the vault folder **`Devlog/`** (not a parent `Devlog2`).
- Write game design under **`Devlog/Product/`**.
- Leave **`Devlog/Kit/`** for universal guides (updated via Pull `-IncludeMeta`).
- Put game-only Cursor rules under **`.cursor/rules/product/`** (never PushBack). Kit rules stay in **`.cursor/rules/kit/`**.
- Put game-only skills under **`.cursor/skills/product/`**. Kit skills stay in **`.cursor/skills/kit/`**.

### 6. Smoke in Studio

- Play Solo: server `Main` + client `Main` start.
- **]** — Live Admin (if enabled).
- **G** — Dev Admin Menu (default project only; mocktest trees).
- Confirm no missing `require` for `Shared.vfx` / Packages.

### 7. Ongoing kit sync

```powershell
.\scripts\kit-bootstrap.ps1 -Pull -IncludeMeta   # preferred (tooling always tip)
.\scripts\template-kit.ps1 -Pull                 # code kit (self-updates script)
.\scripts\template-kit.ps1 -Pull -IncludeMeta    # + Devlog/Kit + kit rules/skills
```

Game work stays in `src/` + `Devlog/Product/` — Pull does not overwrite those.

---

## Path B — Adopt into an existing repo

1. Add remotes as in §2 (`template` fetch-only).
2. Ensure Rojo maps match the template (`default.project.json` vendor paths) — copy from RBXTemplate if missing.
3. Ensure `src/*/Main.*.luau` and `ProfileConfig` exist (game layer).
4. Run:

```powershell
.\scripts\kit-bootstrap.ps1 -Pull -IncludeMeta
```

5. Continue from §3 branding / §4 packages / §5–6 smoke.

If histories diverge badly, prefer Path A (fresh clone) then copy game-only assets in.

---

## After bootstrap — where to build

| Work | Where |
|------|--------|
| This game’s features | `src/`, `Devlog/Product/` |
| Reusable kit improvements | `vendor/StarterKit/`, `Devlog/Kit/` → **Maketemplate** / PushBack |
| Folder meanings | [[Kit/Feature/StarterKit/Folder-Map]] |
| Feature into kit | [[Kit/Feature/StarterKit/Maketemplate]] |

## Related

- [[Kit/Feature/StarterKit/README]] — pillars  
- `.cursor/rules/kit/template-kit-sync.mdc` — Pull / PushBack phrases  
- `.cursor/rules/kit/project-folder-map.mdc` — always-on map  
