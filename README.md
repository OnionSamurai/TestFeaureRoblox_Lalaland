# Feature_dev

Roblox feature development place — synced with [Rojo](https://github.com/rojo-rbx/rojo) 7.x.

## Getting started

```bash
rojo build -o "Feature_dev.rbxlx"    # one-off place file
rojo serve default.project.json      # live sync (dev)
```

Open the place in Roblox Studio and connect the Rojo plugin. For prod-shaped sync: `rojo serve production.project.json`.

## Repo layout

| Area | Repo | Studio (dev Rojo) |
|------|------|-------------------|
| Server | `src/server/` | `ServerScriptService.Server` |
| Client | `src/client/` | `StarterPlayerScripts.Client` |
| Shared | `src/shared/` | `ReplicatedStorage.Shared` |

**Production placement:** `@repo-folder-map` · [`Devlog/Feature/Architecture/Server-Namespace-Hierarchy.md`](Devlog/Feature/Architecture/Server-Namespace-Hierarchy.md)

## Mocktest (dev only)

| Area | Repo | Studio |
|------|------|--------|
| Client mocktest | `src/client_mocktest/` | `StarterPlayerScripts.Mocktest` |
| Server mocktest | `src/server_mocktest/` | `ServerScriptService.Mocktest` |
| Mocktest blocks | `src/shared/Mocktest/` | `ReplicatedStorage.Shared.Mocktest` |

**Structure & conventions:** [`Devlog/Feature/Moocktestlist/Mocktest-Structure.md`](Devlog/Feature/Moocktestlist/Mocktest-Structure.md) · **script index:** [`Featurelist.md`](Devlog/Feature/Moocktestlist/Featurelist.md)

**Agent:** `@mocktest-feature-mirror`

## Devlog

Design and architecture notes live in `Devlog/` (Obsidian vault; not synced to Studio). Entry: [`Devlog/Feature/README.md`](Devlog/Feature/README.md).
