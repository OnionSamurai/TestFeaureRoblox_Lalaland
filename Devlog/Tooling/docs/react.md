# React, React Roblox, React Flipper

**Packages:**

- `react` = `jsdotlua/react@17.2.1`
- `reactroblox` = `jsdotlua/react-roblox@17.2.1`
- `reactflipper` = `grilme99/react-flipper@2.1.5`

**Wally:** `react`, `reactroblox`, `reactflipper`

React for Luau with Roblox host (createInstance, reconciliation) and Flipper hooks for animation.

---

## Require

```lua
local React = require(path.to.Packages.react)
local ReactRoblox = require(path.to.Packages.reactroblox)
local ReactFlipper = require(path.to.Packages.reactflipper)
```

React Roblox provides `createElement` and Roblox-specific types; use it to mount components into Instance trees.

---

## React Roblox

- **ReactRoblox.createRoot(container)** – Create a root (e.g. container = ScreenGui or a Frame).
- **root:render(element)** – Render a React element tree.
- **React.createElement(component, props, ...children)** – Build elements.
- **ReactRoblox.createPortal(children, container)** – Render into a different Instance (e.g. another ScreenGui).

Components are functions or class-like tables; use hooks (useState, useEffect, etc.) in function components.

---

## React Flipper

Hooks to use Flipper motors inside React components:

- **useMotor(initialValues)** – GroupMotor; returns current values and setGoal.
- **useSpring(value, options)** – Single spring motor.
- **useLinear(value, options)** – Linear motor.

Use these to animate UI (size, position, opacity) from React state.

---

## With Charm

Charm has optional React bindings (`react-charm`) for `useAtom` in React components. This project uses Charm separately; you can read Charm atoms in components and subscribe for re-renders, or use a binding layer if you add react-charm later.

---

## With Janitor

When unmounting a tree or destroying the container, ensure React root is unmounted and any Flipper motors/listeners are cleaned up. React Roblox’s root may expose destroy/unmount; pair with Janitor for any extra connections (e.g. Charm subscriptions, custom signals).

---

## Summary

- **react** – Core React (elements, hooks, reconciliation).
- **reactroblox** – Roblox host (createRoot, createElement for Roblox instances).
- **reactflipper** – useSpring, useLinear, useMotor for animation inside React.
