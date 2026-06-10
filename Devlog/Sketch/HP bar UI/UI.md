---
title: "Battle UI sketch — layout & workflow"
date: 2026-05-06
feature_area: battle-ui
doc_type: design
status: sketch
tags:
  - devlog/sketch
  - devlog/battle-ui
related:
  - "[[Tooling/Gui-Scrape-Workflow]]"
  - "[[Tooling/Userassembly-Vibecode]]"
  - "[[Sketch/README]]"
  - "[[Feature/CoreLog/Game-Design]]"
  - "[[Feature/CoreLog/Battle-HP-Bar-UI]]"
---

# Battle UI sketch (Genshin-like combat HUD)

Early **layout intent** only. Orb art, sizing polish, and final components (e.g. energy orb meshes/images) ship **later** — structure and zones come first.

## Reference visual

![[SummonUI+character.png]]

(See also `Summoon.canvas` in this folder for a loose Canvas map.)

## Screen zones (summary)

Think of one **battle `ScreenGui`** named **`CardHand`** with zones under **`BattleHudRoot`** → **`HudBattleDesignCanvas`** (1920×1080 authoring space × uniform scale — see **`[[Feature/CoreLog/Battle-HP-Bar-UI]]`**). Party HUD follows **`Summoon.canvas`**: **`Main GUi`** holds **player HP plate** (**`BattleEnergyCluster`**) and **summon-only** HP strips (**Summon 1–3**) (`HudZone_MainParty`); top bar + decks unchanged structurally.

| Zone | Placement | Contents (v1 intent) |
|------|------------|----------------------|
| **Top bar** | Top of screen | Generator wheels + encounter / reward / spell lines (`HudZone_TopBar`). |
| **Main party panel** | Top-left (`Main GUi`) | **Player** HP + energy (**`BattleEnergyCluster`**, snapshot **`playerHp*`**); **Summon1–3** bars bound to **`summons[]` / roster** (not mirrored into **`playerHp*`**). |
| **Lower left** | Bottom area | **Player card deck** (`HudZone_BottomLeft_PlayerDeck`). |
| **Lower right** | Bottom area | **Monster deck** placeholder (`HudZone_BottomRight_MonsterDeck`). |

## Interaction notes (sketch-level)

- **Decks**: Each deck maintains **its own** cooldown timer and visual mask (player deck ≠ monster deck).
- **Draw**: Tap deck to draw; “card on top” / flip layer shows the **incoming** card before or during draw (exact timing TBD in feature spec).

## Deferred / adjustable

- **Orb**: Temporary **color orb** or simple `ImageLabel` shell; swap assets when art is ready.
- **Exact UDim2, fonts, ZIndex**: Tuned after first Studio pass.

## Studio ↔ repo workflow (“user = eyes”)

We follow **`[[Tooling/Userassembly-Vibecode]]`**: you lay out and name instances in **Studio Explorer**; implementation code lives in the repo.

1. **You** build the `ScreenGui` hierarchy and rough positions in Studio (what you see is the source of truth for layout).
2. **You** select the branch to export, edit **`PRESET`** if needed (default **`sketch`**), paste **`tools/studio/GuiHierarchyScraper_Standalone.luau`** into the **Command Bar**, Enter.
3. **Copy** Output into **`tools/studio/Temp/Temp.md`**. Use **`Position_design_1080p` / `Size_design_1080p`** → **`CardHandMaster`** `HUD_*` keys. See **`[[Tooling/Gui-Scrape-Workflow]]`** and **`tools/studio/BattleHud-Layout-1080p.md`**.
4. **AI / repo** maps that tree to Rojo paths, modules, and runtime wiring (orb swap later without redoing the whole tree). Cursor: **`@studio-scrape-to-ui`** or *"output is in Temp — draw the UI"*.

## Promotion path

Authoritative HP UI log: **`[[Feature/CoreLog/Battle-HP-Bar-UI]]`**. Keep this file as layout **sketch**; update that CoreLog when data flow or HUD structure changes.


