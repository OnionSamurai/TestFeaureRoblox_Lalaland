# Janitor

**Package:** `howmanysmall/janitor` @ 1.18.3  
**Wally:** `janitor = "howmanysmall/janitor@1.18.3"`

Lightweight cleanup utility for connections, instances, threads, promises, and custom objects. **Use Janitor whenever you create resources that must be disposed** to avoid memory leaks.

---

## Require

```lua
local Janitor = require(path.to.Packages.janitor)
```

---

## Create

```lua
local janitor = Janitor.new()
```

---

## Add items for cleanup

### `Add(object, methodName?, index?)`

- **object** – Thing to clean up (Instance, RBXScriptConnection, function, thread, Tween, etc.).
- **methodName** – How to clean: `"Destroy"`, `"Disconnect"`, `"Cancel"`, or `true` for functions/threads (calls function or `task.cancel`).
- **index** – Optional key to get/remove this item later.

Default behavior if you omit `methodName`:

- `RBXScriptConnection` → `"Disconnect"`
- `function` → call it
- `thread` → `task.cancel`
- Other → `"Destroy"`

```lua
-- Instance
janitor:Add(part, "Destroy")
janitor:Add(part, "Destroy", "MyPart")

-- Connection (use with Signal Plus / events)
local conn = signal:Connect(fn)
janitor:Add(conn, "Disconnect")

-- Function (runs on cleanup)
janitor:Add(function() print("Cleaned!") end, true)

-- Thread (cancelled on cleanup)
janitor:Add(task.spawn(loop), true)

-- Tween
janitor:Add(TweenService:Create(...), "Cancel", "CurrentTween")
```

### `AddObject(Constructor, methodName?, index?, ...)`

Creates `Constructor.new(...)` and adds the result. Example: sub-janitor.

```lua
local subJanitor = janitor:AddObject(Janitor, "Destroy")
```

### `AddPromise(promise, index?)`

Tracks a promise; cancels it on cleanup if still pending.

```lua
janitor:AddPromise(Promise.delay(5)):andThen(...):catch(...)
```

---

## Get / remove

- **Get(index)** – Return the object stored under `index`, or `nil`.
- **Remove(index)** – Run cleanup for that index and remove it.
- **RemoveNoClean(index)** – Remove from janitor without running cleanup.
- **RemoveList(...)** – Remove and clean multiple indices.
- **RemoveListNoClean(...)** – Remove multiple without cleaning.
- **GetAll()** – Frozen copy of all indexed objects.

---

## Cleanup

- **Cleanup()** – Run cleanup for every item and clear the janitor. Safe to call multiple times (no-op after first).
- **Destroy()** – Same as Cleanup plus clears the table and removes metatable; instance is unusable after.

You can also call the janitor as a function: `janitor()` runs Cleanup.

---

## Link to Instance

**LinkToInstance(instance, allowMultiple?)**

When the instance is destroyed, the janitor cleans up. If `allowMultiple` is false (default), only one “link” is stored; if true, multiple instances can be linked.

```lua
local folder = Instance.new("Folder")
janitor:Add(fn, true)
janitor:LinkToInstance(folder)
folder:Destroy() -- triggers janitor cleanup
```

**LinkToInstances(...)** – Links several instances and returns a new Janitor; disconnecting that janitor unlinks all.

---

## With Signal Plus

Always add Signal Plus connections to a Janitor so they disconnect on destroy:

```lua
local SignalPlus = require(...)
local Janitor = require(...)

local signal = SignalPlus()
local janitor = Janitor.new()

local conn = signal:Connect(function() end)
janitor:Add(conn, "Disconnect")

-- When done (e.g. UI closed):
janitor:Cleanup()
```

---

## Properties (optional)

- **CurrentlyCleaning** (read-only) – true while Cleanup is running.
- **SuppressInstanceReDestroy** – if true, Instances use `pcall(game.Destroy, object)` instead of `object:Destroy()`.
- **UnsafeThreadCleanup** – use fast defer for thread cleanup (can throw; enable only if needed).
