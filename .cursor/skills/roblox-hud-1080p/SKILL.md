---
name: roblox-hud-1080p
description: >-
  Make any Roblox UI look identical to its 1920×1080 design layout on every
  device (PC, resized window, mobile portrait, Studio device emulator). Use
  when authoring or fixing client UI under `src/client/ui/**`, when the user
  mentions 1080p, design canvas, UIScale, anchor resolution, mobile UI scaling,
  TextScaled, TextTruncate, blurry borders / sub-pixel blur, oversized text on
  phone, pulsing HP numbers, jittery text, ScreenInsets / IgnoreGuiInset, DPI,
  ViewportSize listeners, or wants the UI to "look the same as 1080p" on all
  devices.
---

# Roblox UI: 1080p as the Anchor

Author once at **1920×1080 absolute pixels**, scale the whole canvas uniformly by one root `UIScale`, then choose the correct text + rounding strategy per label so the UI stays pixel-clean and proportional from desktop to phone.

---

## 1. Mental Model

One reference canvas at **1920×1080**. Inside it, all positions, sizes, and font sizes are **absolute design pixels**. The viewport scales the canvas as a single block.

```
ScreenGui
└── UIScale  (root-level; Scale = uniformDesignScale(viewport))
└── DesignCanvas  (Frame; positions/sizes authored at 1080p)
    └── ... real UI ...
```

The `UIScale` is the **only** thing that adapts to the viewport.

---

## 2. The Single Source of Scale

### 2a. Scale formula

```lua
local DESIGN_W, DESIGN_H = 1920, 1080

local function uniformDesignScale(viewport: Vector2): number
    if viewport.X <= 0 or viewport.Y <= 0 then return 1 end
    return math.clamp(math.min(viewport.X / DESIGN_W, viewport.Y / DESIGN_H), 0.25, 4)
end
```

### 2b. Always read `Camera.ViewportSize`

Not `workspace.CurrentCamera.AbsoluteScreenSize`, not OS DPI APIs. `ViewportSize` is the **device-virtualized** pixel rect Roblox actually paints into, so it sidesteps 4K / Retina DPI multiplier clashes.

### 2c. Parent `UIScale` to the **ScreenGui root**

Not to an inner Frame. A nested `UIScale` confuses `ClipsDescendants` on artificially scaled children (cards appear clipped or unclipped at the wrong boundary on phone). One scale, one parent: the root.

### 2d. Debounce viewport listeners

Window resize fires many events per second. Recomputing the scale and re-rendering on every event saturates the CPU.

Use a debounced state hook (about **0.2 s** is a good default):

```lua
-- Pseudocode for any React/Charm/Fusion pattern:
local viewport = useDebounceState(camera.ViewportSize, 0.2)
local scale = uniformDesignScale(viewport)
```

Or, if not using a hook lib, throttle a `GetPropertyChangedSignal("ViewportSize")` callback with `os.clock()`. **Always** `:Disconnect()` on unmount.

### 2e. `ScreenInsets`, not `IgnoreGuiInset`

`IgnoreGuiInset` is a global hack. Prefer the explicit enum:

| Layer | `ScreenInsets` | Why |
|---|---|---|
| Full-bleed backgrounds / VFX | `None` | Cover the topbar + notches |
| Interactive HUD (buttons, hand) | `CoreUISafeInsets` | Stay clear of Roblox topbar + device safe-area |

Use **separate `ScreenGui`s** per layer when both are needed.

---

## 3. Layout Authoring Rules

### 3a. Offset only, no `UDim2.Scale`

Author every `Position` and `Size` with **absolute offset** on a 1080p mental canvas:

```lua
UDim2.fromOffset(330, 85)               -- yes
UDim2.new(0, 330, 0, 85)                -- yes (same thing)
UDim2.new(0.18, 0, 0.07, 0)             -- no — fights UIScale, drifts on aspect change
UDim2.new(0.5, 0, 1, -8)                -- only for full-screen anchors (mod canvas frame),
                                          not for HUD blocks
```

The single root `UIScale` already handles "responsive". Mixing `.Scale` into children produces ungodly drift on non-16:9 viewports.

### 3b. Frame numbers come from a layout helper / scrape

Keep design numbers in a small layout module so they’re one place to retune:

```lua
-- layout/SummonStripLayout.luau
return {
    SummonName = { Position = UDim2.fromOffset(75, 2), Size = UDim2.fromOffset(172, 26) },
    HpBar      = { Position = UDim2.fromOffset(75, 32), Size = UDim2.fromOffset(212, 18) },
}
```

---

## 4. Sub-Pixel Rounding (no blurry edges)

Fractional pixel positions are the #1 cause of blurry borders, soft strokes, and shimmering on resize. Snap once per layout pass.

```lua
local function px(value: number, scale: number): number
    return math.floor(value * scale + 0.5)            -- nearest int
end

local function pxEven(value: number, scale: number): number
    return math.round(value * scale * 0.5) * 2        -- nearest even int
end

local function pxCeil(value: number, scale: number): number
    return math.ceil(value * scale)
end
```

- `px(x, scale)` for general offsets and sizes.
- `pxEven(x, scale)` for elements centered with `AnchorPoint = 0.5, 0.5` — keeps the centerline on a real pixel so 1-pixel strokes don’t blur.
- `pxCeil(x, scale)` for hit/touch targets that must never collapse to 0.

Wrap these in a `usePx(scale)` hook returning `{ px, pxEven, pxCeil }` and call it once per render.

---

## 5. Text Strategies

Roblox text has a **screen-pixel floor** (~8–10 px). When `UIScale` is small (mobile portrait can reach ~0.28), a fixed `TextSize` design value scaled down hits the floor → the glyph **overflows** the shrunken box.

Pick a strategy **per label**, based on what the label contains:

| Label kind | Strategy | Why |
|---|---|---|
| Names / sentences (summon name, encounter title, party name, card label) | `TextScaled = true`, `TextTruncate = None` | Box owns the size; floor cannot overflow it |
| HP / counter strings (`100/100`, `12.3s`) | `TextScaled = true` + **padded** + **monospace `FontFace`** | Avoids floor overflow **and** size pulsing |
| Tight stable numbers (energy `10` in a badge) | Manual `TextSize = round(designSize × scale)` | Stable, sharp, no `TextScaled` jitter |
| Long user-generated text (chat, custom names) | `TextScaled = true` + `UIPadding` (Top/Bottom + Left/Right) | Pads provide breathing room so scale-down stays readable |
| Debug / dev text | Fixed `TextSize` | Look doesn’t matter |

### 5a. Names — `TextScaled = true`

```lua
TextScaled = true,
TextTruncate = Enum.TextTruncate.None,
```

Roblox auto-sizes the glyph to fill the label box at any `UIScale`. The text shrinks with the box instead of clamping to the floor.

### 5b. HP / counter — padded + monospace + `TextScaled`

Two problems compose here:
1. The floor → solved by `TextScaled`.
2. **Pulsing**: with `TextScaled`, `9/100` becomes much taller than `100/100`. Solved by:

**Constant width string:**

```lua
local function paddedHpText(current: number, maxRaw: number): string
    local max = math.max(1, math.floor(maxRaw + 0.5))
    local cur = math.clamp(math.floor(current + 0.5), 0, max)
    local w = #tostring(max)
    return string.format("%" .. tostring(w) .. "d/%" .. tostring(w) .. "d", cur, max)
end
```

**Tabular figures (monospace):** use a font where every digit shares the same advance width:

```lua
Font = Enum.Font.Code,                                -- or RobotoMono via FontFace
-- or:
FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json",
    Enum.FontWeight.Medium, Enum.FontStyle.Normal),
```

Together: padded string + monospace + `TextScaled = true` → no pulsing, no truncation, no overflow on mobile.

### 5c. Tight stable numbers — manual scalar

For 1–2 char counters in tiny badges, `TextScaled` can look soft. Multiply the design size by the canvas scale yourself and round:

```lua
TextSize = math.max(8, math.round(designTextSize * scale))
```

This sidesteps the engine’s **128-pt `TextScaled` cap** and avoids the per-frame layout retry that `TextScaled` triggers when the parent size animates.

### 5d. Long variable text — `UIPadding`

If the label receives unpredictable strings (chat lines, profile bios), add a `UIPadding` child so the engine has room to scale down gracefully without clipping descenders:

```lua
React.createElement("UIPadding", {
    PaddingTop = UDim.new(0, 2),
    PaddingBottom = UDim.new(0, 2),
    PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4),
}),
```

---

## 6. Lifecycle, GC, and Performance

UI scaling code is event-heavy. Sloppy listeners and dangling references will brick low-RAM phones.

### 6a. Always clean up listeners

`Camera`, `Players`, `UserInputService`, `GetPropertyChangedSignal("ViewportSize")` — every connection must:
- be owned by a Janitor / `useEffect` cleanup, **or**
- be `:Disconnect()`ed when the owning UI unmounts.

### 6b. Wipe memory-heavy instance buffers

After destroying `ViewportFrame`s, large `EditableImage` lists, or model-clone arrays, **also** release the underlying Luau references:

```lua
viewportFrame:Destroy()
table.clear(cloneArray)
cloneArray = nil
```

`:Destroy()` releases the instance but the Luau array still pins the Roblox objects until GC runs. On mobile this is the difference between a smooth session and an OOM crash.

### 6c. Cleanup on unmount

Pair every spawn (instance, connection, thread, promise) with a documented teardown. In React, prefer `useEffect` returning a cleanup function. In imperative code, prefer Janitor.

---

## 7. Anti-Patterns

1. **`TextTruncate.AtEnd` on gameplay text.** Truncation evaluates in screen px after `UIScale`; you get `Ston…` even when the string would fit. Use `TextScaled` instead.
2. **Dividing / multiplying `TextSize` by `uiScale` for fit-to-box labels.** Either double-scales (blurry) or makes design-px text overflow shrunken boxes. Use `TextScaled` for those.
3. **Per-viewport multiplier profiles** (`mobile`/`tablet`/`desktop`). They stack with `UIScale` and break the 1080p anchor.
4. **Nested `UIScale`.** Two scale steps compose multiplicatively; clipping breaks; reasoning becomes impossible.
5. **Shrink-to-fit loops per label** (`TextService:GetTextSize`). Different labels end up at different sizes; on mobile they hit the floor unevenly and overlap.
6. **Widening boxes "just for mobile".** Changes the 1080p layout. Use `TextScaled` or `UIPadding`.
7. **`UDim2.Scale` inside the design canvas.** Fights the root `UIScale`. Use offset.
8. **`IgnoreGuiInset` toggle.** Use `ScreenInsets` enum per `ScreenGui` instead.
9. **Forgetting `:Disconnect()`** on `ViewportSize` listeners. Causes silent leaks across map changes.
10. **`:Destroy()` alone for `ViewportFrame`/EditableImage arrays.** Always `table.clear` and nil the references.

---

## 8. Authoring Checklist

When adding or editing UI:

- [ ] All `Position` / `Size` use **offset** in 1080p design pixels
- [ ] One `UIScale` lives on the `ScreenGui` root only
- [ ] Viewport listener is debounced (~0.2 s) and cleaned up on unmount
- [ ] `ScreenInsets` chosen explicitly (no `IgnoreGuiInset` toggle)
- [ ] All offsets pass through `px()` / `pxEven()` for sub-pixel snap
- [ ] Each `TextLabel` matches §5 strategy for its content type
- [ ] HP / counters use **padded text + monospace + `TextScaled`**
- [ ] No `TextSize / uiScale` or `TextSize * uiScale` math except for §5c
- [ ] No `TextTruncate.AtEnd` on gameplay strings
- [ ] All connections in `useEffect` cleanup / Janitor; instance buffers `table.clear`ed

---

## 9. Device Verification

Open in Studio at each preset and inspect:

| Preset | Expected |
|---|---|
| 1920×1080 | Matches design exactly (anchor) |
| 1280×720 | Same proportions, frames smaller |
| Mobile portrait (~393×852) | Frames shrink to ~28%, **no truncation `…`, no overflow** |
| Mobile landscape | Same; bottom safe area respected via `ScreenInsets` |

For each: frames stay inside their containers, names + HP texts fit their boxes, no label pulses on value change, no shimmering on window resize.

If any preset fails, revisit §5 (text) or §4 (rounding) for the offending label — **do not** change the canvas scale formula or the 1080p layout numbers.
