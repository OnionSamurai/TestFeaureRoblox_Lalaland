# UI class pipeline reference

---

## Temp.md template

Paste scrapes into **`tools/studio/Temp/Temp.md`** using separate sections:

```markdown
# UI scrape session — Inventory

## Class scrape
(paste Output from UiClassLibrary/cell + cell--equipped branch)

## Last scrape
(paste Output from Inventory_Scratch grid branch)

## Intent
| Node / class | Role |
|--------------|------|
| inventory/cell | Base slot; icon from server |
| inventory/cell--equipped | CellRoot + TickMark top-right |
| Slot_01..N | UiClass=cell, data-driven |

## Motion — inventory/cell
- hover: scale 1.04, 0.12s
- press: scale 0.98, 0.08s
- equipped: use cell--equipped tree; no scale
```

---

## Attribute → scrape key

Exported on node as `UiAttributes` when using `layout` or `classes` preset:

| Studio attributes | Registry key |
|-------------------|--------------|
| `UiClass=cell`, no scope | `cell` |
| `UiClass=cell`, `UiScope=inventory` | `inventory/cell` |
| `UiClass=cell`, `UiState=hover` | `inventory/cell--hover` or `cell--hover` |
| `UiClass=equipped-badge` on tick child | `equipped-badge` (reusable overlay) |

---

## Composite equipped example (Studio tree)

```text
UiClassLibrary/cell_equipped/     [UiClass=cell] [UiState=equipped]
  CellRoot                        (ImageButton 64×64)
    Bg                            (9-slice background)
    IconArea                      (empty — runtime Image)
    TickMark                      [UiRole=equipped-badge]
      ImageLabel, AnchorPoint (1,0), Position inset top-right
```

**Intent line:** equipped = mount `cell--equipped` tree OR base `cell` + show `TickMark` when `item.equipped`.

---

## Layout slot example (Studio)

```text
Inventory_Scratch/Grid/
  Slot_01   Frame 64×64   [UiClass=cell] [UiScope=inventory]
  Slot_02   Frame 64×64   [UiClass=cell] [UiScope=inventory]
```

Layout scrape exports **positions only** + class refs. Runtime renders N cells from one class definition.

---

## Class vs layout: what each track owns

| Concern | Class track | Layout track |
|---------|-------------|--------------|
| Image / 9-slice | Yes | No |
| Font / text color | Yes (style) | Placeholder text optional |
| Position / size of slot | Canonical cell size in library | Per-slot on panel |
| Hover look | `cell--hover` snapshot | No |
| Hover motion | Motion block | No |
| Equipped tick child | `cell--equipped` tree | No |
| Panel background / columns | No | Yes |
| List/grid spacing | Optional in library template | Yes (`UIListLayout` in layout scrape) |

---

## Reuse across features

| Screen | Layout scratch | Class |
|--------|----------------|-------|
| Inventory | `Inventory_Scratch` | `cell` |
| Shop | `Shop_Scratch` | `cell` or `cell--lg` |
| Live Admin rows | `LiveAdmin_Scratch` | `row-select` (Kit) or new class |
| Battle HUD summon strip | existing battle scrape | Keep `CardHandMaster` keys; adopt classes when art-heavy |

Global classes live in **`src/shared/ui/UiStyleSheet.luau`** (target). Per-feature layout modules stay under `src/client/ui/<feature>/layout/`.

---

## Preset guide

| Goal | Preset | Output keys |
|------|--------|-------------|
| Panel positions + class refs | `layout` on `*_Scratch` | `LayoutGuiProps`, `UiAttributes`, `LayoutProps` |
| Class definitions | `classes` on `UiClassLibrary` | `StyleGuiProps`, `TextGuiProps`, canon `LayoutGuiProps` |
| Visual-only pass | `style` | `StyleGuiProps` |
| Typography-only pass | `text` | `TextGuiProps` |
| Battle HUD (legacy agents) | `sketch` | merged `GuiProps` |
| Nudge after implement | `positions` / `tune` | layout subset |
| Emergency pixel clone | `full` (rare) | all layer tables + deduped merged `GuiProps` |

---

## Pairing with AdminPanelKit

| UI type | Path |
|---------|------|
| Flat operator panels (tokens only) | `AdminPanelKit` + `AdminPanelTokens` — no class library required |
| Image-heavy / inventory / shop | `@ui-class-pipeline` + `UiStyleSheet` |
| Promote kit chip to class | Add `btn-chip` to library; Kit delegates to sheet |

---

## ScraperRunMeta checks

Same as `@studio-scrape-to-ui`: viewport 1920×1080, note `subtree_root_FullName`, distinguish class vs layout scrape in Temp section headers (not only meta).
