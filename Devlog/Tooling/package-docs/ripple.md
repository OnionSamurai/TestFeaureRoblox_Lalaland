# Ripple

**Package:** `littensy/ripple` @ 0.9.3  
**Wally:** `ripple = "littensy/ripple@0.9.3"`

UI/UX library by the Charm author (Littensy). Provides primitives for Roblox UI (e.g. buttons, layout, theming). Depends on `evaera/promise` (Promise).

---

## Require

```lua
local Ripple = require(path.to.Packages.ripple)
```

---

## Usage

Ripple is typically used to build UI components and layouts. The package structure is minimal in the index (wally.toml + src). For full API and patterns, check the source under `Packages/_Index/littensy_ripple@0.9.3/ripple/` or the upstream repo.

Use with **Janitor** when creating UI that can be destroyed: add any connections or created instances to a Janitor and call Cleanup when the UI is removed.
