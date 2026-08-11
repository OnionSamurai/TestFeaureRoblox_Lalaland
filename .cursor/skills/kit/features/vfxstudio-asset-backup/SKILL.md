---
name: vfxstudio-asset-backup
description: >-
  [Roblox][Studio][VFX Studio] Back up and restore local VFX Studio library presets from settings.json
  before uninstall or reinstall. Use when the user asks to save VFX Studio presets, backup VFXstudio
  assets, restore plugin presets, find where VFX Studio stores local presets, or migrate settings after
  reinstall. NOT for in-game VFX orchestrator wiring (vfx-orchestrator-wiring) or battle VFX remotes
  (vfx-broadcast).
disable-model-invocation: true
---

# VFX Studio asset backup

VFX Studio saves **local library presets** to a per-plugin `settings.json` on disk. Uninstalling the plugin **deletes that folder** — presets are not cloud-synced.

## Paths (Windows)

| Piece | Location |
|-------|----------|
| User ID folder | `%LOCALAPPDATA%\Roblox\<ROBLOX_USER_ID>\` |
| VFX Studio settings | `InstalledPlugins\135581141962270\settings.json` |
| Preset payload key | `VFX_STUDIO_MASTER_DATA_V2` → `savedVFX` |
| Property presets | `VFX_STUDIO_MASTER_DATA_V2` → `propertySets` |

**Plugin ID:** `135581141962270` (VFX Studio marketplace plugin). If reinstall creates a different folder, list `InstalledPlugins` and pick the folder whose `settings.json` contains `VFX_STUDIO_MASTER_DATA_V2`.

**Find user ID:** only numeric folders under `%LOCALAPPDATA%\Roblox\` (e.g. `3516141855`).

**Default backup dir:** `%USERPROFILE%\Documents\VFXStudio_Backup\`

## What counts as a saved preset

Top-level library entries in `savedVFX` have both `Name` and `CameraFieldOfView`. Child emitter names inside a preset hierarchy (e.g. `Switch Sphere` inside `Switch Summon`) are **not** separate saved presets.

## Backup workflow

1. **Close Roblox Studio** completely (no `RobloxStudioBeta` in Task Manager).
2. Resolve paths (user ID + plugin folder).
3. Copy `settings.json` to backup dir as `VFXStudio_settings_backup.json`.
4. Optionally export presets-only JSON (`savedVFX` + `propertySets`) for a smaller file.
5. Report preset names, file size, and last modified time.

**Script (optional):**

```powershell
powershell -File .cursor/skills/features/vfxstudio-asset-backup/scripts/backup-vfxstudio-settings.ps1
```

## Restore workflow (verified)

1. Close Studio.
2. Uninstall / reinstall VFX Studio if needed.
3. Open Studio once, open the plugin, then **close Studio** (creates fresh `settings.json`).
4. Rename existing `settings.json` → `settings.json.old` (safety).
5. Copy `VFXStudio_settings_backup.json` into the plugin folder; rename to `settings.json`.
6. Open Studio → VFX Studio → confirm presets in the library list.

## Inspect without copying

```powershell
powershell -File .cursor/skills/features/vfxstudio-asset-backup/scripts/list-vfxstudio-presets.ps1
```

## Agent checklist

- [ ] Studio closed before reading/writing `settings.json`
- [ ] Confirmed `VFX_STUDIO_MASTER_DATA_V2` in target file
- [ ] Listed top-level `savedVFX` presets (not hierarchy child names)
- [ ] Backup path reported to user
- [ ] Warn before uninstall: plugin folder deletion is what loses presets

## Anti-patterns

- Backing up only `Plugin.rbxm` — that is the plugin binary, not presets
- Editing `InstalledPlugins\0\settings.json` for marketplace VFX Studio data (wrong folder for this plugin)
- Restoring while Studio is open (file may be overwritten on exit)
- Assuming `Switch Sphere`-style child names are separate library presets

## Related

- In-game VFX: `@vfx-orchestrator-wiring`, `@vfx-broadcast`
- Studio GUI scrape: `@studio-scrape-to-ui`
