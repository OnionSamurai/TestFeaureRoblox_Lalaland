# Scrape → repo mapping reference

Design space: **1920×1080** (`CardHandMaster.REFERENCE_WIDTH/HEIGHT`). All `*_design_1080p` values are integers in that space.

---

## GuiProps fields → use

| Field | Use |
|-------|-----|
| `Size_design_1080p.width` / `.height` | `UDim2.fromOffset(w, h)` or `HUD_*_W/H` |
| `Position_design_1080p.X` / `.Y` | Absolute on screen at scrape; subtract canvas or parent for repo paste |
| `Position_design_1080p_netGuiInset` | Outer panel vs fullscreen canvas (see BattleHud-Layout-1080p.md) |
| `Position_UDim2` / `Size_UDim2` | Authoring UDim2 when design px missing (fallback) |
| `AnchorPoint` | React `AnchorPoint` if non-default |
| `ZIndex` | React `ZIndex` |
| `LayoutOrder` | React `LayoutOrder` or list slot order |
| `FontFace` | `FontFace` or `Font` on TextLabel |
| `TextSize` | Design px text size (apply roblox-hud-1080p text strategy) |
| `TextScaled` | Pass through when scrape says true |
| `Text` | Sample string only—not gameplay copy |
| `BackgroundTransparency` / `ImageTransparency` | 1 = invisible shell |

**Usually ignore on sketch:** `BackgroundColor3`, `Image`, `TextColor3`, `SliceCenter`, duplicate `AbsolutePosition_px` if `*_design_1080p` present.

---

## Battle HUD: node name → file → keys

| Scrape `Name` (typical) | File | What to update |
|-------------------------|------|----------------|
| `Main GUi` | `CardHandMaster.luau` | `HUD_MAIN_PARTY_W/H`, `HUD_MAIN_PARTY_POS_X/Y` |
| `PlayerMountColumn` | `HandChrome.luau` | Uses `HUD_MAIN_PARTY_PLAYER_POS_*`, `HUD_PLAYER_CLUSTER_W` |
| `BattleEnergyCluster`, `Player` | `CardHandMaster.luau` | `HUD_PLAYER_CLUSTER_W/H` |
| `PlayerBodyUI` | `layout/BattleEnergyClusterLayout.luau` | `PlayerBodyUI.Position/Size` |
| `Orb`, `Profile`, `HpBar`, `EnergyBar`, `HpLabel`, … | `BattleEnergyClusterLayout.luau` | Matching table keys |
| Summon slot outer frame | `CardHandMaster.luau` | `HUD_SUMMON_SLOT_W/H` |
| `SummonBodyUI` | `layout/SummonStripLayout.luau` | `SummonBodyUI` + children |
| `SummonName`, `HpBar`, `Profile`, `Portrait`, `Orb` | `SummonStripLayout.luau` | Matching keys |
| Top bar cluster | `CardHandMaster.luau` | `HUD_TOP_CLUSTER_HEIGHT`, `HUD_TOP_CLUSTER_W` |

Runtime wiring: **`HandChrome.luau`** mounts `HudZone_MainParty`, `BattleEnergyCluster`, `summonHpStripStacked` ×3.

---

## Relative offset formula

For inner node **C** under parent **P** (same scrape or two branch scrapes):

```
offsetX = C.Position_design_1080p.X - P.Position_design_1080p.X
offsetY = C.Position_design_1080p.Y - P.Position_design_1080p.Y
```

Write in layout module:

```lua
Position = UDim2.fromOffset(offsetX, offsetY),
Size = UDim2.fromOffset(C.Size_design_1080p.width, C.Size_design_1080p.height),
```

---

## Example (summon strip)

Scrape `SummonBodyUI`:

```lua
GuiProps = {
  Position_design_1080p = { X = 59, Y = 164 },
  Size_design_1080p = { width = 330, height = 85 },
  ZIndex = 2,
}
```

→ `SummonStripLayout.luau`:

```lua
SummonBodyUI = {
  Position = UDim2.fromOffset(27, 17),  -- relative to slot outer frame from child−parent math
  Size = UDim2.fromOffset(330, 85),
},
```

Outer slot: `HUD_SUMMON_SLOT_W = 353`, `HUD_SUMMON_SLOT_H = 102` from slot root `Size_design_1080p`.

---

## ScraperRunMeta

| Meta key | Meaning |
|----------|---------|
| `scrape_profile` | `sketch` = lean; don't expect colors/images |
| `GameViewport_px` | Viewport at scrape; prefer 1920×1080 |
| `GuiInset_viewport_px` | Frozen inset; use netGuiInset fields for canvas alignment |
| `Parent_of_subtree_anchor` | Parent slice when scraping a branch—use for relative math |
| `subtree_root_FullName` | Which instance was dumped |

---

## Non–battle HUD

If scrape root is **not** under CardHand battle chrome:

1. Find or create a **`layout/*Layout.luau`** module (offset-only table).
2. Add **`REFERENCE_*`** constants to a feature master or local layout table.
3. Mount under an existing **`ScreenGui`** with one root **`UIScale`** (see **`roblox-hud-1080p`**).
4. Do not assume `HUD_*` keys apply—only battle HUD uses `CardHandMaster` party keys today.
