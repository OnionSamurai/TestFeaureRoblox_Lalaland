# Mocktest pipeline (starter kit)

Layered dev-only harness layout. See `@mocktest-feature-mirror`.

## Layers

| Layer | Path | Ships prod? |
|-------|------|-------------|
| Shared blocks | `vendor/StarterKit/shared/Mocktest/` | Yes (inert if unused) |
| Client wiring | `vendor/StarterKit/client_mocktest/` | **No** |
| Server wiring | `vendor/StarterKit/server_mocktest/` | **No** |
| Policy | `vendor/StarterKit/shared/config/MocktestPolicy.luau` | Yes (`enabled()` false on live places) |

## Starter kit harnesses

- **G → Dev Admin Menu** — `client_mocktest/admin/DevAdminMenu*`
- **PlayVfx demo** — `PlayVfxDemo` (localClient) · `PlayVfxDemoBroadcast` (all clients)
- **VFX Command Bar** — `server_mocktest/vfx/VfxOrchestratorCommands`

Index: `Devlog/Kit/Feature/Moocktestlist/Featurelist.md`
