# Flipper

**Package:** `alreadypro/flipper` @ 2.0.0  
**Wally:** `flipper = "alreadypro/flipper@2.0.0"`

Animation library built around **motors** and **goals**. Use for smooth numeric animation (UI, springs, tweens).

---

## Require

```lua
local Flipper = require(path.to.Packages.flipper)
```

---

## Concepts

- **Motor** – Holds a numeric value that changes over time (SingleMotor, GroupMotor).
- **Goal** – Target or curve: Spring, Linear, Instant.

---

## SingleMotor

```lua
local motor = Flipper.SingleMotor.new(initialValue)
motor:setGoal(Flipper.Spring.new(targetValue, { frequency = 4, dampingRatio = 0.75 }))
motor:onStep(function(value)
    -- Update UI or instance property
    label.Size = UDim2.new(0, value * 100, 0, 20)
end)
```

Goals:

- **Flipper.Spring.new(value, options)** – Spring (frequency, dampingRatio).
- **Flipper.Linear.new(value, options)** – Linear tween (velocity or duration).
- **Flipper.Instant.new(value)** – Jump immediately.

---

## GroupMotor

Multiple values (e.g. X, Y, Z or multiple UI values). Create with a table of initial values; setGoal with a table of goals; onStep receives a table of values.

---

## Cleanup

Stop stepping and destroy motor when the UI or object is removed. Use **Janitor** to track connections and call motor:destroy() if the API provides it, or store the motor and set goal to a final value and remove listeners.

---

## With React

Use **react-flipper** (`reactflipper`) for hooks like `useSpring`, `useLinear`, `useMotor` so React components can drive Flipper motors. See [react.md](react.md) for React + React Roblox + React Flipper.
