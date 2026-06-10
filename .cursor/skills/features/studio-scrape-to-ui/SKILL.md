---
name: studio-scrape-to-ui
description: >-
  Interprets Roblox Studio GUI hierarchy scrapes (tools/studio/Temp/Temp.md,
  GuiProps trees, Position_design_1080p, Size_design_1080p) and implements or
  updates client UI in the repo (CardHandMaster, HandChrome, layout modules).
  Use when the user pasted scraper Output into Temp, says "output is in Temp",
  "draw the UI from scrape", "mirror Studio layout", mentions GuiHierarchyScraper,
  ScraperRunMeta, or asks to map Studio Explorer layout to React/Luau HUD code.
---

# Studio scrape → UI implementation

Turn **Studio scrape dumps** into **shipped UI code**. The user lays out in Explorer; you read **`tools/studio/Temp/Temp.md`** (or pasted Output) and update the repo—not a 1:1 clone of every prop unless preset was **`full`**.

Pair with **`roblox-hud-1080p`** for runtime UIScale, text strategy, and rounding.

---

## Trigger checklist

When any of these appear, **read Temp first**, then implement:

- `tools/studio/Temp/Temp.md` or "output is in Temp"
- Lua tree with `GuiProps`, `Children`, `ScraperRunMeta`
- `Position_design_1080p`, `Size_design_1080p`, `*_netGuiInset`
- "Draw / build / mirror UI from scrape"

---

## Workflow

```
Task Progress:
- [ ] 1. Read scrape (Temp.md Last scrape or user paste)
- [ ] 2. Identify scope (party panel / player cluster / summon strip / top bar / other)
- [ ] 3. Extract design px + hierarchy + typography + ZIndex
- [ ] 4. Map to repo targets (see reference.md)
- [ ] 5. Apply inset / parent-relative math (BattleHud-Layout-1080p.md)
- [ ] 6. Edit code; keep theme/assets flexible unless full scrape
- [ ] 7. Summarize what changed and which nodes drove which numbers
```

### Step 1 — Read the dump

1. Open **`tools/studio/Temp/Temp.md`** → section **`## Last scrape`** (or user-pasted block).
2. Confirm **`ScraperRunMeta`**: `scrape_profile`, viewport, `GuiInset_viewport_px`, `subtree_root_FullName`.
3. Walk the tree: `Name`, `ClassName`, `GuiProps`, `LayoutProps`, `Children`.

**Scrape shape (recognize this pattern):**

```lua
{
  ScraperRunMeta = { scrape_profile = "sketch", ... },
  Name = "Main GUi",
  ClassName = "Frame",
  GuiProps = {
    Position_design_1080p = { X = ..., Y = ... },
    Size_design_1080p = { width = ..., height = ... },
    ZIndex = ...,
    -- sketch: Position_UDim2, Size_UDim2, FontFace, TextSize, ...
  },
  Children = { ... },
}
```

### Step 2 — Intent, not clone

| From scrape | Implement |
|-------------|-----------|
| `Size_design_1080p` | Outer frames → **`CardHandMaster`** `HUD_*` or layout module `Size` |
| `Position_design_1080p` (vs canvas) | `HUD_MAIN_PARTY_POS_*` or parent-relative offset |
| Child − parent design px | Inner `layout/*.luau` `Position` / `Size` |
| `ZIndex`, `LayoutOrder` | Matching React props |
| `FontFace`, `TextSize`, `TextScaled` | Label props; follow **`roblox-hud-1080p`** §5 by label kind |
| `BackgroundTransparency`, `ImageTransparency` | Shell / placeholder visibility only |
| `Color3`, `Image` asset ids | **Skip** on `sketch` unless user asked for pixel-perfect |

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

- `Devlog/Tooling/Gui-Scrape-Workflow.md` — human workflow + presets
- `tools/studio/BattleHud-Layout-1080p.md` — paste math
- `Devlog/Feature/CoreLog/Battle-HP-Bar-UI.md` — player vs summon partitions
- `tools/studio/GuiHierarchyScraper_Standalone.luau` — output field definitions
