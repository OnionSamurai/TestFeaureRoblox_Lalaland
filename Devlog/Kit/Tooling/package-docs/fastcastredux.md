# FastCast Redux

**Package:** `ulferno/fastcastredux` @ 13.2.1  
**Wally:** `fastcastredux = "ulferno/fastcastredux@13.2.1"`

Projectile/raycast-based gun library: simulate bullet travel with raycasts (hitscan-style) so bullets don’t rely on physical parts. **One caster per gun**; reuse the caster for each shot.

---

## Require

```lua
local FastCast = require(path.to.Packages.fastcastredux)
```

---

## Important rules

- **One caster per gun** – Create the caster once (e.g. when the gun is equipped), then call Fire on that caster for each shot.
- **Do not create a new caster per shot** – The caster holds gun settings (accuracy, speed, etc.).

---

## Create caster

```lua
local caster = FastCast.new()
```

Caster has:

- **LengthChanged** – Signal (bullet length / travel).
- **RayHit** – Signal when ray hits something.
- **RayPierced** – Signal when ray pierces (if using pierce).
- **CastTerminating** – Signal when cast ends.
- **WorldRoot** – Default `workspace`; set if needed.

---

## Fire a cast

1. **FastCast.newBehavior()** – Build behavior (raycast params, max distance, acceleration, canPierce, cosmetic bullet template/container, etc.).
2. **caster:Fire(origin, direction, velocity, behavior)** – Fire the cast.

See the [FastCast API docs](https://etithespirit.github.io/FastCastAPIDocs) for full behavior options and event payloads.

---

## Cleanup

When the gun is destroyed or unequipped, disconnect caster signals and stop firing. Use **Janitor** to track connections:

```lua
local janitor = Janitor.new()
janitor:Add(caster.LengthChanged.Connect(...), "Disconnect")
janitor:Add(caster.RayHit.Connect(...), "Disconnect")
-- etc.
-- When gun is removed: janitor:Cleanup()
```

---

## Summary

- **FastCast.new()** – One caster per gun.
- **FastCast.newBehavior()** – Configure raycast, distance, pierce, cosmetics.
- **caster:Fire(origin, direction, velocity, behavior)** – Fire.
- Use Janitor to clean up caster signal connections.
