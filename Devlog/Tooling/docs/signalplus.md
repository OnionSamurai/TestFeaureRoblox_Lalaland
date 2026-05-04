# Signal Plus

**Package:** `goldnpc/signalplus` @ 3.5.0  
**Wally:** `signalplus = "goldnpc/signalplus@3.5.0"`

Fast, typed signal (event) module. **Use Signal Plus for custom events** and decoupled communication; clean up connections with Janitor.

---

## Require

```lua
local SignalPlus = require(path.to.Packages.signalplus)
```

The module is a **constructor**: call it to create a new signal (no `.new`).

```lua
local signal = SignalPlus()
```

---

## API

### Connect(callback)

Add a listener. Returns a connection object with:

- **Connected** (boolean)
- **Disconnect()** – Remove this listener

```lua
local connection = signal:Connect(function(arg1, arg2)
    print(arg1, arg2)
end)
-- Later:
connection:Disconnect()
```

### Once(callback)

Same as Connect but automatically disconnects after the first fire.

```lua
signal:Once(function(msg) print(msg end)
signal:Fire("hi")  -- prints "hi"
signal:Fire("again")  -- no print
```

### Wait()

Yields the current thread until the next fire; returns the arguments passed to Fire.

```lua
local a, b = signal:Wait()
```

### Fire(...)

Invoke all connected callbacks (and resume any Wait()) with the given arguments. Callbacks run in deferred threads.

```lua
signal:Fire("hello", 42)
```

### DisconnectAll()

Removes all listeners. Does not destroy the signal object.

### Destroy()

Removes all listeners and clears the signal’s metatable so it can’t be used again.

---

## Typing (Luau)

Signals can be typed by the arguments they fire:

```lua
-- Conceptual: Signal<(string, number)>
signal:Fire("name", 100)
signal:Connect(function(name: string, count: number) end)
local name, count = signal:Wait()
```

---

## With Janitor

Always clean up connections when the owner (e.g. UI, module) is destroyed:

```lua
local Janitor = require(...)
local SignalPlus = require(...)

local signal = SignalPlus()
local janitor = Janitor.new()

local conn = signal:Connect(function() end)
janitor:Add(conn, "Disconnect")

-- When done:
janitor:Cleanup()
```

If the signal itself is owned by the same lifecycle, add it too:

```lua
janitor:Add(signal, "Destroy")
```

---

## Summary

| Method           | Description                          |
|------------------|--------------------------------------|
| `Connect(fn)`    | Add listener; returns connection     |
| `Once(fn)`       | Fire once then disconnect            |
| `Wait()`         | Yield until next Fire; returns args  |
| `Fire(...)`      | Notify all listeners                 |
| `DisconnectAll()`| Remove all listeners                 |
| `Destroy()`      | Remove all and invalidate signal     |
