# GUI scrape workflow (Studio → repo)

How to pass **layout intent** from Studio to the repo without drowning the AI in every property.

Related: **`[[Tooling/Userassembly-Vibecode]]`** · **`[[Sketch/HP bar UI/UI]]`** · `tools/studio/BattleHud-Layout-1080p.md`

---

## What you are doing

1. **You** build and name the Gui hierarchy in Studio Explorer (visual source of truth).
2. **You** select the branch to share (e.g. `Main GUi`, `BattleEnergyCluster`, one summon strip).
3. **You** paste **`tools/studio/GuiHierarchyScraper_Standalone.luau`** into the **Command Bar** and run it.
4. **You** copy **Output** into **`tools/studio/Temp/Temp.md`** (or a feature note).
5. **AI / repo** mirrors structure and numbers into code (`CardHandMaster`, React chrome, etc.).

The scraper does **not** replace your eyes—it exports what you selected so code can match **size, position, depth, and typography** without Studio access.

---

## Core of “good UI” data (what actually matters)

| Need | Why | In scrape |
|------|-----|-----------|
| **Hierarchy** | Names + parent/child tree = component boundaries | `Name`, `ClassName`, `Children` |
| **Placement** | Where and how big on the design canvas | `Position_UDim2`, `Size_UDim2`, `AnchorPoint` |
| **Design paste** | Numbers for `CardHandMaster` / 1080p canvas | `Position_design_1080p`, `Size_design_1080p`, `*_netGuiInset` when aligning party panel |
| **Layer / order** | Draw order and list layout | `ZIndex`, `LayoutOrder` |
| **Typography** | Readable labels without guessing fonts | `Text`, `FontFace`, `TextSize`, `TextScaled` |
| **Shell visibility** | Know if a frame is a transparent hitbox | `BackgroundTransparency`, `ImageTransparency` |

**Usually skip for first pass:** full `Color3`, image asset ids, stroke, slice rects, every absolute px duplicate—the repo can choose art and theme; you already fixed **geometry and structure**.

That is the point of the **`sketch`** preset (default): enough to implement, not so much that implementation becomes a brittle copy-paste clone.

---

## Presets (`PRESET` at top of standalone script)

Edit the line `local PRESET = "sketch"` before pasting into Command Bar.

| Preset | When | Output weight |
|--------|------|----------------|
| **`sketch`** | **Default.** New layout, HP bar zones, handing work to AI | Lean |
| **`layout`** | Need absolute px + full design fields on a branch | Medium |
| **`positions`** | Nudging X/Y only after first implementation | Small |
| **`tune`** | Diff-friendly UDim2 pass (no design px block) | Small |
| **`full`** / **`fullHud`** | Pixel-perfect clone of entire ScreenGui (colors, images, all props) | Heavy |

**Rule of thumb:** start with **`sketch`**. Escalate to **`layout`** if paste math is wrong. Use **`full`** only when you deliberately want a 1:1 Studio clone.

---

## Selection tips

- Select the **smallest branch** that answers your question (one summon strip, not the whole ScreenGui).
- Set Game view to **1920×1080** when you want design px to match authoring ~1:1.
- Scratch **StarterGui** layouts: keep **`Enabled = false`** during Play so they do not stack on shipped **`CardHand`** (see `BattleHud-Layout-1080p.md`).
- For battle HUD party column: scrape **`BattleEnergyCluster`** and **`SummonBodyUI`** branches separately when syncing player vs summon strips.

---

## After the scrape

- Paste Output under **Last scrape** in `tools/studio/Temp/Temp.md`.
- Copy **`Position_design_1080p` / `Size_design_1080p`** (or netGuiInset deltas) into **`CardHandMaster`** keys per `BattleHud-Layout-1080p.md`.
- Promote stable structure to **`[[Feature/CoreLog/Battle-HP-Bar-UI]]`** when data flow changes—not every scrape dump.

---

## Why not “scrape everything always”?

A full dump is accurate but **context-heavy**: colors and asset ids constrain the AI to mimic Studio literally instead of implementing the same **layout intent** in React/Rojo. The sketch preset keeps **your** decisions (tree, size, position, depth, font) and leaves **theme and assets** to the codebase—usually faster and easier to maintain.

See **`[[Sketch/HP bar UI/Tooling.canvas]]`** for the same idea in note form.

---

## AI reads Temp (agent)

When scrape Output lives in **`tools/studio/Temp/Temp.md`** and you ask to **draw / mirror / implement UI**, the agent should follow the project skill **`@studio-scrape-to-ui`**:

1. Read **`## Last scrape`** in Temp (or pasted block).
2. Map `GuiProps` / tree names → **`CardHandMaster`**, **`layout/*Layout.luau`**, **`HandChrome`** (see skill **`reference.md`**).
3. Apply paste math from **`tools/studio/BattleHud-Layout-1080p.md`**; use **`roblox-hud-1080p`** for text and scaling rules.

Trigger phrases: *output is in Temp*, *draw UI from scrape*, *mirror Studio layout*, *GuiProps tree*.

Human preset guide stays above; implementation details live in **`.cursor/skills/features/studio-scrape-to-ui/`**.
