# Game layer (`src/`)

Per-game code lives here. The reusable starter kit is under **`vendor/StarterKit/`**.

| Keep in `src/` | Goes in `vendor/StarterKit/` |
|----------------|------------------------------|
| `server/Main.server.luau`, `client/Main.client.luau` | VFX, Status, Live Admin, Debug, kit bootstrap |
| `server/config/ProfileConfig.luau` (store names) | `LiveAdminConfig`, `LogPolicy` |
| Battle / cards / summons / economy / game UI | Anything you intend to push back to RBXTemplate |
| `*_mocktest/` game harnesses | Kit admin shell pieces (when split) |
| `server/Remotes` (game + kit remotes) | Template Remotes baseline under vendor (reference) |

When you add game Shared/Client/Server modules, map them in `default.project.json` (and production) alongside the vendor entries.
