# Mocktest index (starter kit)

Dev-only harnesses under `src/*_mocktest`. Production sync omits mocktest Rojo paths (`production.project.json`).

## Dev Admin Menu (G)

| key | side | category | Module |
|-----|------|----------|--------|
| `PlayVfxDemo` | server | vfx | `server_mocktest/vfx/PlayVfxDemoMocktest` |
| `TestVfxClick` | info | vfx | `client/vfx/triggers/TestVfxClickSpawn.client.luau` (always on) |
| ~~`FluidSurface`~~ | — | world | **Promoted to production** (2026-07-20): now `src/client/world/SquishySurface.luau` + `src/shared/world/SquishySurfaceDeform.luau`, started from `Main.client.luau`. Tag `Squishy` activates; silent without tags. Mocktest files removed. |

Wiring: `client_mocktest/admin/DevAdminMenu*` · `server_mocktest/admin/MocktestRegistry` · `DevAdminMenuNetwork`

## Command Bar

| Module | Usage |
|--------|--------|
| `server_mocktest/vfx/VfxOrchestratorCommands` | Select VFXset → emit / preview |

## Policy keys

`src/shared/config/MocktestPolicy.luau` — `Workspace.Mocktest_<Key> = false` to disable one harness.

Agent: `@mocktest-feature-mirror` · Structure: `Devlog/Kit/Feature/Moocktestlist/Mocktest-Structure.md`
