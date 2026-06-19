---
title: GUI scrape workflow (Studio → repo)
date: 2026-06-18
feature_area: tooling
doc_type: guide
status: active
tags:
  - devlog/tooling
  - devlog/ui
related:
  - "[[Tooling/Userassembly-Vibecode]]"
  - "[[Sketch/UI/HP bar UI/UI]]"
  - "[[Feature/CoreLog/Battle-HP-Bar-UI]]"
---

# GUI scrape workflow (Studio → repo)

Pass **layout intent** and **component class definitions** from Studio to the repo without drowning the AI in duplicate props per slot.

**Agent skills:** `@ui-class-pipeline` (authoring + classes) · `@studio-scrape-to-ui` (implementation) · `@roblox-hud-1080p` (runtime scale/text)

Related: `tools/studio/BattleHud-Layout-1080p.md` · `tools/studio/GuiHierarchyScraper_Standalone.luau`

---

## Two-track model (recommended)

| Track | What you scrape | Studio folder | Temp section | How often |
|-------|-----------------|---------------|--------------|-----------|
| **1 — Classes** | How a component **looks** (image, 9-slice, fonts, state trees) | `StarterGui/UiClassLibrary/` | `## Class scrape` | Rarely (when art/class changes) |
| **2 — Layout** | Where slots sit on a **panel** (`UiClass` refs only) | `StarterGui/*_Scratch/` | `## Last scrape` | Often (layout tuning) |

**Why two tracks:** one inventory with 40 cells should not export 40× full `GuiProps`. Scrape **`cell` once**, layout references `UiClass = cell` forty times.

> [!note] Scraper layers
> The standalone scraper exports **three layers** plus **UiAttributes** (`UiClass`, `UiScope`, `UiState`, `UiRole`, `UiComponent`). Use the right preset per track — do not `full` a whole panel daily.

---

## Studio folder layout

All scratch ScreenGuis: **`Enabled = false`** during Play (avoid stacking on shipped HUD).

```text
StarterGui/
  UiClassLibrary/       ← orphan components (define before panels)
    cell/
    cell--equipped/     ← e.g. CellRoot + TickMark top-right
    btn-primary/
  UiStateBoard/         ← optional: default / hover / equipped side-by-side
  Inventory_Scratch/    ← panel layout only
  LiveAdmin_Scratch/
  CardHand scratch…     ← battle HUD (existing)
```

**Order:** component phase (library) → class scrape → layout phase (panel) → layout scrape → Intent + Motion in Temp.

---

## Attributes (Studio contract)

Set on GuiObjects. The **`layout`** and **`classes`** presets export them as `UiAttributes` on each node. Still mirror behavior in **`## Intent`** when wiring is non-obvious.

| Attribute | Example | Purpose |
|-----------|---------|---------|
| `UiClass` | `cell` | Shared visual recipe |
| `UiScope` | `inventory` | Optional context override (`shop/cell`) |
| `UiState` | `equipped` | On library template: `default`, `hover`, `equipped` |
| `UiRole` | `equipped-badge` | Child semantics (tick mark, icon slot) |
| `UiComponent` | `Kit.selectRow` | Map to `AdminPanelKit` when flat admin |

---

## What you are doing (full loop)

1. **Component phase** — build solo look in `UiClassLibrary` (not inside Inventory).
2. **Class scrape** — select library branch → Command Bar scraper → paste **`## Class scrape`** in `tools/studio/Temp/Temp.md`.
3. **Layout phase** — build panel; tag slots with `UiClass` only (plain Frame shells).
4. **Layout scrape** — select panel branch → paste **`## Last scrape`** in Temp.
5. **Intent + Motion** — behavior, equipped rules, hover tweens (not drawable in Studio).
6. **AI / repo** — `@studio-scrape-to-ui` maps classes → `UiStyleSheet`, layout → feature layout modules / `CardHandMaster`.

The scraper does **not** replace your eyes—it exports what you selected so code matches **structure and numbers** without Studio access.

---

## Core data (multi-layer model)

Each scrape node may export up to three prop tables (plus flex children):

| Layer | Preset | Table key | What it carries |
|-------|--------|-----------|-----------------|
| **Layout** | `layout` | `LayoutGuiProps` | Position, Size, AnchorPoint, design px, ZIndex, LayoutOrder, shell transparency |
| **Style** | `style` | `StyleGuiProps` | BackgroundColor3, Image, SliceCenter, ScaleType, borders |
| **Text** | `text` | `TextGuiProps` | FontFace, TextSize, TextScaled, alignment, sample `Text` |
| **Class nav** | `layout`, `classes` | `UiAttributes` | `UiClass`, `UiScope`, `UiState`, `UiRole`, `UiComponent` |
| **Flex** | `layout`, `classes` | `LayoutProps` | UIListLayout, UIGridLayout, UIPadding, constraints |

### Layout track (`layout` preset)

| Need | Why | In scrape |
|------|-----|-----------|
| **Hierarchy** | Component boundaries | `Name`, `ClassName`, `Children` |
| **Placement** | Size/position on 1080p canvas | `LayoutGuiProps.Position_design_1080p`, `Size_design_1080p`, `AnchorPoint` |
| **Class ref** | Reuse look | `UiAttributes.UiClass` (+ scope/state) |
| **Layer / order** | Draw order, lists | `ZIndex`, `LayoutOrder`, `LayoutProps` |
| **Shell visibility** | Hitbox vs visible | `BackgroundTransparency`, `ImageTransparency` |

Nodes tagged **`UiClass`** export **geometry + shell transparency only** — inline colors/images/fonts are stripped on the layout pass.

### Class track (`classes` preset on `UiClassLibrary`)

| Need | Why | In scrape |
|------|-----|-----------|
| **Image / 9-slice** | Button/cell art | `StyleGuiProps.Image`, `SliceCenter`, `ScaleType` |
| **Typography** | Font/size/color | `TextGuiProps.FontFace`, `TextSize`, `TextColor3` |
| **Canonical size** | Cell template bounds | `LayoutGuiProps.Size_design_1080p`, `AnchorPoint` |
| **State trees** | Equipped + tick child | Full `Children` under `cell--equipped` |
| **Child roles** | Wiring | `UiAttributes.UiRole` on tick/icon children |

**Legacy:** `sketch` merges layout + lean text into one `GuiProps` table (battle HUD). Prefer `layout` for new panel work.

---

## States: hover, equipped, composites

Studio cannot animate hover in edit mode. Use **static state snapshots** + **motion notes**.

| Kind | Draft how | Where |
|------|-----------|-------|
| **Visual state** (equipped + tick top-right) | Build `cell--equipped` tree in library or state board | Class scrape |
| **Hover look** (brighter border) | `cell--hover` snapshot OR motion-only brighten | Class scrape or Motion |
| **Motion** (scale 1.04) | Not a Frame | `## Motion` in Temp |

**Equipped example:** `cell--equipped` contains `CellRoot` + child `TickMark` (`ImageLabel`, top-right). Scrape the **whole branch** once.

---

## Presets (`PRESET` at top of standalone script)

Edit `local PRESET = "layout"` before Command Bar paste.

| Preset | Layer | When | Output |
|--------|-------|------|--------|
| **`layout`** | Layout | **Default for panels.** `*_Scratch` geometry + `UiAttributes` + flex | `LayoutGuiProps`, `LayoutProps` |
| **`style`** | Style | Visual pass on a class branch or one-off art node | `StyleGuiProps` |
| **`text`** | Text | Typography pass on labels/buttons | `TextGuiProps` |
| **`classes`** | Style + text + canon size | **`UiClassLibrary`** branch (preferred over `full`) | All three layer tables + `UiAttributes` |
| **`sketch`** | Layout + text (legacy) | Battle HUD — merged `GuiProps` for older agents | `GuiProps` |
| **`positions`** | Layout subset | Nudging X/Y after first implementation | Position fields only |
| **`tune`** | Layout subset | Diff-friendly UDim2 nudge pass | Small |
| **`full`** / **`fullHud`** | All layers (optimized) | Emergency pixel clone only — deduped, no redundant px breakdown | Layered tables + merged `GuiProps` |

**Rule of thumb:**

- **Layout scratch** → `layout` (exports `UiClass` attributes automatically).
- **UiClassLibrary** → `classes` once per class/state change; add `style`/`text` passes only when splitting work.
- **`full` on whole live panel** → avoid (class + layout tracks instead).
- **Battle HUD** → `sketch` or `layout` + manual text if labels matter.

---

## Temp.md structure

```markdown
## Class scrape
(Output from UiClassLibrary)

## Last scrape
(Output from panel scratch)

## Intent
- inventory/cell: …
- Slot_*: UiClass=cell

## Motion — inventory/cell
- hover: scale 1.04, 0.12s
```

Trigger phrases for agents: *output is in Temp*, *draw UI from scrape*, *mirror Studio layout*, *class scrape*, *UiClass*.

---

## Selection tips

- Select the **smallest branch** that answers your question (one summon strip, one `cell` class, not whole ScreenGui).
- Game view **1920×1080** when design px should match authoring ~1:1.
- Scratch layouts: **`Enabled = false`** during Play.
- Battle HUD party column: scrape **`BattleEnergyCluster`** and **`SummonBodyUI`** separately when syncing player vs summon strips.
- **Do not** define `cell` art inside Inventory — use `UiClassLibrary` then reference from slots.

---

## After the scrape

- Paste into `tools/studio/Temp/Temp.md` under the correct section header.
- Battle HUD: copy design px into **`CardHandMaster`** per `BattleHud-Layout-1080p.md`.
- Class-based UI: update **`src/shared/ui/UiStyleSheet.luau`** (target) from class scrape.
- Promote stable structure to feature CoreLog when **data flow** changes—not every scrape dump.

---

## Why not “scrape everything always”?

A full dump per panel is accurate but **context-heavy**: the AI mimics Studio literally instead of implementing **layout intent + shared classes**. Two tracks keep **your** geometry and **your** class art while code stays maintainable.

See **`[[Sketch/HP bar UI/Tooling.canvas]]`** for the battle HUD sketch angle.

---

## AI implementation (agent)

When scrape Output is in Temp and the user asks to **draw / mirror / implement UI**:

1. Read **`@ui-class-pipeline`** if `## Class scrape` or `UiClass` Intent present.
2. Follow **`@studio-scrape-to-ui`** — map layout numbers; merge class trees into style sheet.
3. Apply **`@roblox-hud-1080p`** for UIScale and text rules.

Human guide: this note. Implementation detail: `.cursor/skills/features/studio-scrape-to-ui/` and `.cursor/skills/features/ui-class-pipeline/`.

---

## Quick decision

| UI type | Workflow |
|---------|----------|
| Flat admin (tokens, lists) | `AdminPanelKit` + layout scrape optional |
| Image-heavy (inventory, shop, previews) | **Two-track** class + layout |
| Battle HUD party column | Existing `CardHandMaster` + layout modules (class track when art-heavy) |
