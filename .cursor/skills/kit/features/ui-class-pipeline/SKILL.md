---
name: ui-class-pipeline
description: >-
  [Luau][Roblox][UI] Studio-first UI authoring — orphan components in UiClassLibrary,
  layout scratch with UiClass tags, two-track scrape (layout + classes), state board for
  hover/equipped, motion spec, cross-project reuse via UiStyleSheet. Use when designing
  inventory cells, admin panels, or any UI where React-from-chat guesses images/9-slice/hover;
  when user mentions UiClass, UiScope, class library, component-first layout-second, or
  USS/UXML-style separation. Pair with @studio-scrape-to-ui for implementation. NOT for
  scraper Luau changes unless user requests tools work; NOT for shipping UiStyleSheet module
  without explicit code request.
disable-model-invocation: true
---

# UI class pipeline (Studio → classes → layout → code)

Roblox has no CSS. This pipeline separates **what a component looks like** (class) from **where it sits** (layout), so agents implement from your Studio truth instead of guessing images, 9-slice, hover, or equipped overlays.

Pair with **`@studio-scrape-to-ui`** (repo implementation) and **`@roblox-hud-1080p`** (runtime scale/text). Human workflow: **`Devlog/Tooling/Gui-Scrape-Workflow.md`**.

---

## When to use

- User drafts UI in Studio and instructs AI what to fix ("this button image", "tick top-right when equipped").
- Repeatable components (`cell`, `btn-primary`, `row-select`) used across inventory, shop, Live Admin, battle HUD.
- React-from-chat produced wrong assets, hover, or element inventory.
- User asks: component first then layout, class library, two-track scrape, state board.

**Do not use for:** one-off pixel tweaks only → existing `positions` / `tune` presets. Full bidirectional Studio ↔ runtime sync — not this pipeline.

---

## Mental model (Unity UXML/USS → Roblox)

| Unity UI Toolkit | This pipeline |
|------------------|---------------|
| UXML (structure + slots) | **Layout track** — panel scratch, positions, `UiClass` refs |
| USS (classes) | **Class track** — `UiClassLibrary` + `UiStyleSheet` (code) |
| Prefab | `AdminPanelKit` / feature component wrapping a class |
| `:hover` pseudo | **State snapshots** + **motion spec** (code) |

---

## Studio folder layout

All scratch under **`StarterGui`**, **`Enabled = false`** during Play.

```text
StarterGui/
  UiClassLibrary/          ← Track 2: define looks (scrape rarely)
    cell/
    cell--equipped/        ← composite: CellRoot + TickMark child
    equipped-badge/
    btn-primary/
  UiStateBoard/            ← optional: all states side-by-side for your eyes
  Inventory_Scratch/       ← Track 1: layout only (scrape often)
  LiveAdmin_Scratch/
```

**Rule:** define components as **solo orphans** in `UiClassLibrary` first. Layout screens only place shells tagged with `UiClass` — do not invent cell art inside Inventory.

---

## Attributes (contract — exported as `UiAttributes`)

Set on each `GuiObject` in Studio. The **`layout`** and **`classes`** presets export them on each node. Duplicate non-obvious wiring in Temp `## Intent` when needed.

| Attribute | Example | Meaning |
|-----------|---------|---------|
| `UiClass` | `cell` | Shared visual recipe name |
| `UiScope` | `inventory` | Optional skin/context override (`shop/cell`) |
| `UiState` | `equipped` | On library template: `default`, `hover`, `equipped`, `equipped-hover` |
| `UiRole` | `equipped-badge` | Semantic child for wiring (tick mark, icon slot) |
| `UiComponent` | `Kit.selectRow` | Maps to existing kit function when applicable |

**Class key in code:** `scope/class` if scoped (e.g. `inventory/cell`), else global `cell`.

---

## Workflow (ordered)

```
Task progress:
- [ ] 1. Component phase — build orphan in UiClassLibrary (+ state variants)
- [ ] 2. Class scrape — UiClassLibrary branch → Temp ## Class scrape
- [ ] 3. Layout phase — panel scratch; slots reference UiClass only
- [ ] 4. Layout scrape — panel branch → Temp ## Last scrape
- [ ] 5. Intent + Motion — behavior, data binding, tweens (Temp)
- [ ] 6. Agent implements — @studio-scrape-to-ui + UiStyleSheet / Kit
```

### Phase 1 — Component (class track)

1. Create canonical size (e.g. 64×64 `cell`) in `UiClassLibrary/cell`.
2. For states, either separate folders (`cell--hover`, `cell--equipped`) or `UiStateBoard` row.
3. **Equipped with child overlay:** build full tree in `cell--equipped` — e.g. `CellRoot` + `TickMark` (`ImageLabel`, top-right anchor). Scrape captures **children**, not a flat prop list.
4. Scrape **library branch only** (smallest subtree). Paste under **`## Class scrape`** in `tools/studio/Temp/Temp.md`.

### Phase 2 — Layout (layout track)

1. Build panel chrome + slot positions in `*_Scratch`.
2. Each slot: plain `Frame` shell, attributes `UiClass = cell`, optional `UiScope = inventory`.
3. No per-slot images/fonts — references only.
4. Scrape panel branch. Paste under **`## Last scrape`**.

### Phase 3 — Intent + motion (not drawable in Studio)

Add to Temp:

```markdown
## Intent
- inventory/cell: equipped shows TickMark child from cell--equipped scrape
- hover: scale CellRoot 1.04, 0.12s; TickMark stays corner-anchored

## Motion — inventory/cell
- hover: scale 1.04, 0.12s, Quad Out
- press: scale 0.98, 0.08s
- equipped: visual swap only (no extra scale)
```

**Visual state** = scraped snapshots. **Motion** = code once per class.

### Phase 4 — Code reuse

- Target module: `src/shared/ui/UiStyleSheet.luau` (shared classes project-wide).
- Feature layout: constants + React list/grid mounting `UiStyleSheet.render("cell", …)`.
- Flat admin: `AdminPanelKit` + `AdminPanelTokens` remain valid; migrate to classes when art-heavy.

---

## Two-track scrape

| Track | Preset | Scrape root | Exports |
|-------|--------|-------------|---------|
| **Layout** | `layout` | `*_Scratch` panel | `LayoutGuiProps`, `LayoutProps`, `UiAttributes`; strips inline style on `UiClass` shells |
| **Classes** | `classes` | `UiClassLibrary` | `StyleGuiProps` + `TextGuiProps` + canonical `LayoutGuiProps` + `UiAttributes` + child trees |

Optional single-layer passes: `style` (visual only), `text` (typography only). Legacy battle HUD: `sketch` merges layout + lean text into `GuiProps`.

> **Scraper:** `tools/studio/GuiHierarchyScraper_Standalone.luau` — set `PRESET` before Command Bar paste. Avoid `full` on whole panels; use `classes` on library branches.

---

## State resolution (runtime)

```text
key = scope .. "/" .. class   (or class if global)
if equipped and hovered → key .. "--equipped-hover"
elseif equipped           → key .. "--equipped"
elseif hovered            → key .. "--hover"
else                      → key
```

Apply motion from Motion block on top of resolved visual key.

---

## Anti-patterns

| Don't | Do instead |
|-------|------------|
| Ask AI to draft visual UI from chat only | Studio library + scrape + Intent |
| Scrape 40 inventory slots for cell art | Scrape `cell` once; layout refs class |
| Define `cell` look inside Inventory panel | Orphan in `UiClassLibrary` |
| Expect Studio to animate hover | State board snapshots + motion spec |
| `full` scrape on whole ScreenGui daily | Layout track lean; class track on library only |
| Duplicate class per screen | Global `cell`; use `UiScope` only when look truly differs |

---

## Agent triggers

- "UiClass", "class library", "component first layout second", "state board", "equipped tick"
- Temp has **`## Class scrape`** and **`## Last scrape`**
- User instructs adjustments with node names + class keys

**Implementation handoff:** `@studio-scrape-to-ui` — map layout numbers; merge class scrape into `UiStyleSheet` or Kit.

---

## Additional resources

- [reference.md](reference.md) — attribute table, Temp template, composite equipped example
- `Devlog/Tooling/Gui-Scrape-Workflow.md` — human preset guide
- `@studio-scrape-to-ui` — battle HUD and generic layout implementation
- `@roblox-hud-1080p` — UIScale and text strategy
