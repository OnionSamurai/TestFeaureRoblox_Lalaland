# Battle HUD — 1920×1080 design reference

All **CardHand** layout numbers (including battle chrome) are authored in **design pixels** on a **1920×1080** canvas:

- `CardHandMaster.REFERENCE_WIDTH` = **1920**
- `CardHandMaster.REFERENCE_HEIGHT` = **1080**

Runtime: **`HandApp`** mounts **`HudBattleDesignCanvas`** (`REFERENCE_WIDTH`×`REFERENCE_HEIGHT` offset frame) under `BattleHudRoot` with **`UIScale = computeUniformDesignScale(viewport)`** — `min(vpW/refW, vpH/refH)` only. Chrome + bottom hand stripe live **inside** that canvas so **edit vs Play** match when the viewport is the same aspect as authoring.

## Critical: do not stack two party HUDs

- **Live battle UI** is the **`CardHand` ScreenGui** created by `src/client/bootstrap/CardHand.luau` (React `HandApp` / `HandChrome`).
- A **StarterGui** scratchpad (e.g. **`HP bar` → `Main GUi`**) is fine for layout **only if** it is **`Enabled = false`** (or not under StarterGui) when you press **Play**. Otherwise it clones into **PlayerGui** and draws **on top of** `CardHand` — wrong scale, double HP bars, and “runtime ≠ editor” confusion.
- **Match `ScreenGui` policy** when interpreting scrapes: shipped `CardHand` uses **`IgnoreGuiInset = true`**, **`ClipToDeviceSafeArea = false`**, and (when supported) **`ScreenInsets = None`**. If your **Studio** scratch uses **`IgnoreGuiInset = false`** / **`CoreUISafeInsets`**, raw **`AbsolutePosition_px`** sits in a **different origin** than runtime’s fullscreen HUD canvas—the party stack will look vertically off even at 1920×1080.
- **`GuiHierarchyScraper_Standalone.luau`** (Command Bar paste; use **`sketch`** for battle HUD or **`layout`** for geometry-only) emits preset-dependent fields. See **`Devlog/Tooling/Gui-Scrape-Workflow.md`**. Layout fields live in **`LayoutGuiProps`** (`layout` preset) or merged **`GuiProps`** (`sketch`). On **`layout`** / **`sketch`** / **`full`** presets:
  - **`ScraperRunMeta.GuiInset_viewport_px`** — snapshot **`GuiService:GetGuiInset()`** during the scrape.
  - **`AbsolutePosition_px_netGuiInset`** / **`Position_design_1080p_netGuiInset`** — absolute coords **minus** that inset (then × uniform scale for `*_design_1080p_netGuiInset`).
  Use those for **`Main GUi` vs `HudBattleDesignCanvas`** deltas when aligning to **fullscreen-top-left canvas** semantics.
  - **Inner** layout (fractions vs `HUD_MAIN_PARTY_*`, child − parent): **unchanged by inset** `(C − inset) − (P − inset) == C − P`.
- **`APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY`** (`CardHandMaster`): default **`true`** — runtime adds **`GetGuiInset()/uiScale`** on `HudZone_MainParty`. If you re-paste **`HUD_MAIN_PARTY_POS_*`** using **`Position_design_1080p_netGuiInset` − canvas …_netGuiInset** from a fresh scrape, set this to **`false`** so inset is not applied twice.

## Tuning from Studio

1. Set the **Game** view to **1920×1080** when you want scraper **Absolute** pixels to match design space ~1:1.
2. Select the UI **branch** (not necessarily the whole ScreenGui) and run **`GuiHierarchyScraper_Standalone.luau`** in the Command Bar (`PRESET = "sketch"` for battle HUD; `layout` if you only need geometry).
3. Paste Output into **`tools/studio/Temp/Temp.md`** (or keep a dedicated dump note).
4. Copy **`ScraperRunMeta`** lines into your note—they record **viewport** + **GuiInset** used for the dump.
5. For each `GuiObject` you care about, read:
   - **`Position_design_1080p`** / **`Size_design_1080p`** — viewport-origin (includes Roblox header offset in Y when Studio uses inset mode).
   - **`Position_design_1080p_netGuiInset`** / **`AbsolutePosition_px_netGuiInset`** — **subtract `GuiInset` first**, then optional uniform scale (`*_design_*`). Prefer for **`Main GUi`** absolute placement vs **`HudBattleDesignCanvas`** top-left (**fullscreen**) when reconciling scrape vs **`CardHand`**.
   - **`Size_design_1080p`** / **`Size_px`** — **unchanged** (inset does not affect size).
   - **`AbsolutePosition_px`** / **`AbsoluteSize_px`** — raw on-screen scrapes.
6. Copy values into **`CardHandMaster`**, e.g. party panel from **`Main GUi`** in Temp:
   - `HUD_MAIN_PARTY_W`, `HUD_MAIN_PARTY_H`
   - `HUD_PLAYER_CLUSTER_W`, `HUD_PLAYER_CLUSTER_H`, `HUD_MAIN_PARTY_PLAYER_POS_X/Y` (scale vs panel)
   - `HUD_SUMMON_*`, `HUD_SUMMON_SLOT_W/H` — three summon strips stacked **inside** the panel (`Sketch/BattleUI/Summoon.canvas`)
   - `HUD_TOP_CLUSTER_HEIGHT`

`HandChrome` is **only** **`REFERENCE_*` coordinates** — no UIScale inside. **`HudZone_MainParty`** position uses **`HUD_MAIN_PARTY_POS_X` / `HUD_MAIN_PARTY_POS_Y`** (paste from scrape). Top bar stays **design-width** `HUD_TOP_CLUSTER_W` (+ wheel overflow).


## Notes

- **`GuiInset`** varies by platform/client. With **`APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY`** (default **true**), runtime nudges **`HudZone_MainParty`** by **`GetGuiInset()/uiScale`**. When you standardize pastes on **`Position_design_1080p_netGuiInset` − canvas `_netGuiInset`**, toggle **`APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY`** to **false**. **`ScraperRunMeta`** freezes inset at scrape time—re-run scraper after client UI changes if needed.
- Older scraper builds used **independent** X/Y scale for `design_1080p` (distorted on non-16:9). Current script uses **uniform** scale; re-scrape if old dumps looked wrong after paste into `CardHandMaster`.

## Related

- `tools/studio/GuiHierarchyScraper_Standalone.luau`
- `Devlog/Tooling/Gui-Scrape-Workflow.md`
- `src/client/ui/CardHand/CardHandMaster.luau`
- `Devlog/Sketch/BattleUI/UI.md`
- `Devlog/Sketch/BattleUI/Summoon.canvas` — node chain (Player HP → Summon HP ×3 → Main GUI container note)
