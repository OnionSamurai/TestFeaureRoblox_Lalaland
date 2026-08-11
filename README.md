# Feature_dev

Roblox game place — game code in **`src/`**, reusable kit in **`vendor/StarterKit/`** (from [RBXTemplate](https://github.com/OnionSamurai/RBXTemplate)).

## Quick start

```bash
rojo serve default.project.json      # live sync (dev + mocktest)
rojo serve production.project.json   # prod-shaped (no mocktest trees)
```

## Layout

| Path | Role |
|------|------|
| **`vendor/StarterKit/`** | Reusable kit — Pull / PushBack with template |
| **`src/`** | This game — battle, cards, summons, economy, … |
| **`Devlog/Kit/`** | Universal guides (sync with `-IncludeMeta`) |
| **`Devlog/Product/`** | This game’s diary / Feature / TaskNotes |
| **`scripts/template-kit.ps1`** | `-Pull` / `-PushBack` |

Folder map: [`Devlog/Kit/Feature/StarterKit/Folder-Map.md`](Devlog/Kit/Feature/StarterKit/Folder-Map.md)

## Git remotes

| Remote | Points at | Use |
|--------|-----------|-----|
| **`origin`** | This game (`TestFeaureRoblox_Lalaland`) | **Push project** — `git push origin` |
| **`template`** | `RBXTemplate` (fetch only; push URL `DISABLED`) | **Pull** / **Push template** via script |

```powershell
# Refresh kit code from template
.\scripts\kit-bootstrap.ps1 -Pull
.\scripts\kit-bootstrap.ps1 -Pull -IncludeMeta   # + Devlog/Kit + kit rules/skills

# Send kit-only changes back to RBXTemplate (PR branch)
.\scripts\template-kit.ps1 -PushBack -Topic <short-name>
```

If you only say **push**, say whether you mean **push project** or **push template**.

## Mocktest (dev Rojo only)

| Area | Disk | Studio |
|------|------|--------|
| Client mocktest | `src/client_mocktest/` | `StarterPlayerScripts.Mocktest` |
| Server mocktest | `src/server_mocktest/` | `ServerScriptService.Mocktest` |

Index: [`Devlog/Product/Feature/Moocktestlist/Featurelist.md`](Devlog/Product/Feature/Moocktestlist/Featurelist.md)
