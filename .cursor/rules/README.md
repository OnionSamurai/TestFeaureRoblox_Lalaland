# Cursor rules layout

| Folder | Role | PushBack / `-IncludeMeta`? |
|--------|------|----------------------------|
| **`kit/`** | Universal starter-kit rules (every game from RBXTemplate) | **Yes** — whole folder |
| **`product/`** | **This game only** — never ship to RBXTemplate | **No** |

Agents: prefer editing kit rules only when changing shared template behavior. Game-specific agent policy goes under `product/`.
