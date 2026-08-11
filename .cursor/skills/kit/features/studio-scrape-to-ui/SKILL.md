---
name: studio-scrape-to-ui
description: >-
  Interprets Roblox Studio GUI hierarchy scrapes (tools/studio/Temp/Temp.md,
  GuiProps trees, Position_design_1080p, UiClass refs) and implements or updates
  client UI in the repo (CardHandMaster, HandChrome, layout modules, UiStyleSheet).
  Use when the user pasted scraper Output into Temp, says "output is in Temp",
  "draw the UI from scrape", "mirror Studio layout", mentions GuiHierarchyScraper,
  ScraperRunMeta, ## Class scrape, or asks to map Studio Explorer layout to React/Luau.
  Pair with @ui-class-pipeline for authoring workflow. NOT for Studio folder setup alone.
---

# Studio scrape → UI implementation

Turn **Studio scrape dumps** into **shipped UI code**. The user lays out in Explorer; you read **`tools/studio/Temp/Temp.md`** (or pasted Output) and update the repo—not a 1:1 clone of every prop unless preset was **`full`**.

Pair with **`@ui-class-pipeline`** when Temp has class + layout tracks or `UiClass` attributes. Pair with **`roblox-hud-1080p`** for runtime UIScale, text strategy, and rounding.

---

## Trigger checklist

When any of these appear, **read Temp first**, then implement:

- `tools/studio/Temp/Temp.md` or "output is in Temp"
- Lua tree with `GuiProps`, `LayoutGuiProps`, `StyleGuiProps`, `TextGuiProps`, `UiAttributes`, `Children`, `ScraperRunMeta`
- `Position_design_1080p`, `Size_design_1080p`, `*_netGuiInset`
- `## Class scrape` + `## Last scrape` + `## Intent` / `## Motion` sections
- `UiClass`, `UiScope`, `UiState` in Intent or (when shipped) on scrape nodes
- "Draw / build / mirror UI from scrape"

---

## Workflow

```
Task Progress:
- [ ] 1. Read Temp — ## Class scrape (if present), ## Last scrape, ## Intent, ## Motion
- [ ] 2. Identify scope (party panel / inventory / admin / class library / other)
- [ ] 3. If UiClass refs: merge class track → UiStyleSheet; layout track → positions only
- [ ] 4. Extract design px + hierarchy + typography + ZIndex from layout scrape
- [ ] 5. Map to repo targets (see reference.md)
- [ ] 6. Apply inset / parent-relative math (BattleHud-Layout-1080p.md) when battle HUD
- [ ] 7. Edit code; use class registry for images/9-slice; layout for geometry
- [ ] 8. Summarize nodes, classes, and constants updated
```

### Step 1 — Read the dump

1. Open **`tools/studio/Temp/Temp.md`** → section **`## Last scrape`** (or user-pasted block).
2. Confirm **`ScraperRunMeta`**: `scrape_profile`, viewport, `GuiInset_viewport_px`, `subtree_root_FullName`.
3. Walk the tree: `Name`, `ClassName`, layer props (`LayoutGuiProps` / `StyleGuiProps` / `TextGuiProps` or legacy `GuiProps`), `UiAttributes`, `LayoutProps`, `Children`.

**Scrape shape (recognize this pattern):**

```lua
{
  ScraperRunMeta = { scrape_profile = "layout", scrape_layers = { "layout" }, ... },
  Name = "Slot_01",
  ClassName = "Frame",
  UiAttributes = { UiClass = "cell", UiScope = "inventory" },
  LayoutGuiProps = {
    Position_design_1080p = { X = ..., Y = ... },
    Size_design_1080p = { width = ..., height = ... },
    ZIndex = ...,
    -- layout: Position_UDim2, Size_UDim2, AnchorPoint, LayoutOrder, ...
  },
  -- classes / full also export:
  -- StyleGuiProps = { Image = ..., SliceCenter = ..., ... }
  -- TextGuiProps = { FontFace = ..., TextSize = ..., ... }
  -- sketch (legacy) merges layout+text into GuiProps = { ... }
  Children = { ... },
}
```

### Step 2 — Class-aware vs raw scrape

**When Temp has `## Class scrape` or Intent lists `UiClass`:**

| From class track | Implement |
|------------------|-----------|
| Library tree per `UiClass` / `UiState` | `src/shared/ui/UiStyleSheet.luau` (or feature sheet) — include **child trees** (e.g. `TickMark`) |
| `Image`, `SliceCenter`, fonts on library nodes | Class definition only — not repeated per layout slot |
| `## Motion` block | One motion helper per class; do not re-scrape per slot |
| Layout nodes with `UiClass=cell` | React/list: resolve class at runtime; paste **slot geometry** from layout scrape only |

**When raw scrape only (battle HUD default):**

| From scrape | Implement |
|-------------|-----------|
| `LayoutGuiProps.Size_design_1080p` or `GuiProps.Size_design_1080p` | Outer frames → **`CardHandMaster`** `HUD_*` or layout module `Size` |
| `LayoutGuiProps.Position_design_1080p` (vs canvas) | `HUD_MAIN_PARTY_POS_*` or parent-relative offset |
| Child − parent design px | Inner `layout/*.luau` `Position` / `Size` |
| `ZIndex`, `LayoutOrder` | Matching React props |
| `TextGuiProps` / `GuiProps` typography | Label props; follow **`roblox-hud-1080p`** §5 by label kind |
| `BackgroundTransparency`, `ImageTransparency` | Shell / placeholder visibility only |
| `StyleGuiProps` colors/assets | **Skip** on `layout`/`sketch` unless class track or user asked pixel-perfect |
| `UiAttributes.UiClass` | Resolve class at runtime; do not duplicate class art per slot |

### Step 3 — Repo targets (battle HUD default)

| Studio / scrape node | Outer metrics | Inner layout |
|----------------------|---------------|--------------|
| **`Main GUi`** | `CardHandMaster` `HUD_MAIN_PARTY_*`, `HUD_MAIN_PARTY_POS_*` | — |
| **`BattleEnergyCluster`** / **`Player`** | `HUD_PLAYER_CLUSTER_*`, `HUD_MAIN_PARTY_PLAYER_POS_*` | `layout/BattleEnergyClusterLayout.luau` |
| **`PlayerBodyUI`** and children | — | `BattleEnergyClusterLayout.luau` |
| Summon row / **`SummonBodyUI`** | `HUD_SUMMON_SLOT_W/H` | `layout/SummonStripLayout.luau` |
| **`HandChrome`** zones | `HUD_TOP_CLUSTER_*`, deck constants | `HandChrome.luau` structure |

Full name→key table: **[reference.md](reference.md)**.

### Step 4 — Position math

Read **`tools/studio/BattleHud-Layout-1080p.md`** when pasting **outer** panel position:

- **`Size_design_1080p`** → width/height constants directly.
- **Canvas placement**: prefer `Position_design_1080p_netGuiInset` minus canvas origin when aligning to **`HudBattleDesignCanvas`**.
- **Inner offsets**: child `Position_design_1080p` − parent `Position_design_1080p` (inset cancels).
- If using netGuiInset pastes for `HUD_MAIN_PARTY_POS_*`, set **`APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY = false`** in `CardHandMaster` to avoid double inset.

Convert scrape numbers to **`UDim2.fromOffset(x, y)`** in layout modules (offset-only inside design canvas).

### Step 5 — Edit files (minimal diff)

1. **`src/client/ui/CardHand/CardHandMaster.luau`** — panel/slot outer sizes and canvas position.
2. **`src/client/ui/CardHand/layout/BattleEnergyClusterLayout.luau`** — player inner tree.
3. **`src/client/ui/CardHand/layout/SummonStripLayout.luau`** — summon inner tree.
4. **`src/client/ui/CardHand/HandChrome.luau`** / **`BattleEnergyCluster.luau`** — only when structure or ZIndex changes, not for every number tweak.

Do **not** paste the whole Lua tree into a module. Extract **numbers and structure**.

### Step 6 — Verify assumptions

- Scrape from **StarterGui scratch** ≠ Play **`PlayerGui`** clone unless user scraped during Play→Pause (warn if mismatch likely).
- Party column needs **both** `PlayerBodyUI` and `SummonBodyUI` branches when syncing full column (`Devlog/Feature/CoreLog/Battle-HP-Bar-UI.md`).
- Game view **1920×1080** ≈ 1:1 design px at scrape time.

---

## Response format

After implementing, briefly report:

1. **Nodes used** (e.g. `Main GUi`, `SummonBodyUI`)
2. **Constants updated** (which `HUD_*` / layout keys)
3. **Inset flag** if you toggled `APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY`
4. **Deferred** (colors/assets left to codebase theme)

---

## Related docs

- `@ui-class-pipeline` — component-first, class library, state board, two-track scrape
- `Devlog/Tooling/Gui-Scrape-Workflow.md` — human workflow + presets
- `tools/studio/BattleHud-Layout-1080p.md` — paste math
- `Devlog/Feature/CoreLog/Battle-HP-Bar-UI.md` — player vs summon partitions
- `tools/studio/GuiHierarchyScraper_Standalone.luau` — output field definitions
