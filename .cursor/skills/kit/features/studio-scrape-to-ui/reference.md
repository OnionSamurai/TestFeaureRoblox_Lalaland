# Scrape → repo mapping reference

Design space: **1920×1080** (`CardHandMaster.REFERENCE_WIDTH/HEIGHT`). All `*_design_1080p` values are integers in that space.

---

## Layer props → use

| Field | Layer table | Use |
|-------|-------------|-----|
| `Size_design_1080p.width` / `.height` | `LayoutGuiProps` or `GuiProps` | `UDim2.fromOffset(w, h)` or `HUD_*_W/H` |
| `Position_design_1080p.X` / `.Y` | `LayoutGuiProps` or `GuiProps` | Absolute on screen at scrape; subtract canvas or parent for repo paste |
| `Position_design_1080p_netGuiInset` | `LayoutGuiProps` | Outer panel vs fullscreen canvas (see BattleHud-Layout-1080p.md) |
| `Position_UDim2` / `Size_UDim2` | `LayoutGuiProps` | Authoring UDim2 when design px missing (fallback) |
| `AnchorPoint`, `ZIndex`, `LayoutOrder` | `LayoutGuiProps` | React props |
| `FontFace`, `TextSize`, `TextScaled` | `TextGuiProps` or `GuiProps` | Design px text size (`roblox-hud-1080p`) |
| `Text` | `TextGuiProps` | Sample string only—not gameplay copy |
| `Image`, `SliceCenter`, `ScaleType` | `StyleGuiProps` | Class track / `UiStyleSheet` |
| `BackgroundTransparency` / `ImageTransparency` | `LayoutGuiProps` | 1 = invisible shell |
| `UiAttributes.UiClass` etc. | `UiAttributes` | Class key at runtime (`inventory/cell`) |

**Usually ignore on layout track:** `StyleGuiProps`, `TextGuiProps` on nodes with `UiClass` set.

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
GuiProps = {  -- sketch legacy, or full merged
  Position_design_1080p = { X = 59, Y = 164 },
  Size_design_1080p = { width = 330, height = 85 },
  ZIndex = 2,
}
-- layout preset uses LayoutGuiProps with the same keys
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
| `scrape_profile` | `layout`, `classes`, `style`, `text`, `sketch`, `full`, … |
| `scrape_layers` | Which layers this dump carries (`layout`, `style`, `text`) |
| `GameViewport_px` | Viewport at scrape; prefer 1920×1080 |
| `GuiInset_viewport_px` | Frozen inset; use netGuiInset fields for canvas alignment |
| `Parent_of_subtree_anchor` | Parent slice when scraping a branch — `LayoutGuiProps` |
| `subtree_root_FullName` | Which instance was dumped |
| `note_uiClass` | Layout strips inline style on `UiClass` shells |

---

## Non–battle HUD

If scrape root is **not** under CardHand battle chrome:

1. Find or create a **`layout/*Layout.luau`** module (offset-only table).
2. Add **`REFERENCE_*`** constants to a feature master or local layout table.
3. Mount under an existing **`ScreenGui`** with one root **`UIScale`** (see **`roblox-hud-1080p`**).
4. Do not assume `HUD_*` keys apply—only battle HUD uses `CardHandMaster` party keys today.

---

## UiClass layout + class scrape

When **`@ui-class-pipeline`** applies:

| Temp section | Map to |
|--------------|--------|
| `## Class scrape` | `src/shared/ui/UiStyleSheet.luau` — keys like `cell`, `inventory/cell--equipped` |
| `## Last scrape` | Feature `layout/*Layout.luau` or master constants — **geometry + UiClass refs only** |
| `## Intent` | Data binding, roles (`equipped-badge`), which Kit to call |
| `## Motion` | Flipper/spring or tween table on shared cell component |

**Layout node with `UiClass`:** implement one renderer; N slots from list data — do not duplicate class props N times.

**Child in class tree (`TickMark`):** preserve relative offset from class scrape; show/hide from equipped state in code.

**Admin flat panels:** `AdminPanelKit` may stay token-based; map `UiComponent=Kit.selectRow` from Intent when no image class exists.

See **`ui-class-pipeline/reference.md`** for Temp template and attribute keys.
