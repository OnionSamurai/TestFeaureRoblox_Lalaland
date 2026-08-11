# Devlog (Obsidian vault)

Vault root for this project. **Not** Rojo-synced to Roblox Studio.

## Kit vs Product

| Tree | Role | Sync with RBXTemplate? |
|------|------|-------------------------|
| **`Kit/`** | Universal guides — architecture, VFX, tooling, StarterKit | Yes (`-IncludeMeta` / template Pull) |
| **`Product/`** | This game’s diary, TaskNotes, game-specific feature logs | **No** — never PushBack |

```text
Devlog/
  .obsidian/           # vault config (stays at root)
  Kit/
    Feature/           # StarterKit, VFX, Architecture, Moocktestlist (kit)
    Guideline/
    Tooling/
    Teachnique/
    Sketch/
    Inventory/
    Security/
  Product/
    Diary/
    TaskNotes/
    Feature/           # this game’s feature logs + Moocktestlist
    GameDesign/
```

## Wikilinks

Prefer vault paths under Kit/Product, e.g. `[[Kit/Feature/StarterKit/README]]`, `[[Product/Diary/2026-06-04]]`.

**Full navigation:** [[Kit/Feature/StarterKit/Folder-Map]]  
**New project:** [[Kit/Feature/StarterKit/New-Project]]  
**Maketemplate:** [[Kit/Feature/StarterKit/Maketemplate]]
