# Charm

**Package:** `littensy/charm` @ 0.10.0  
**Wally:** `charm = "littensy/charm@0.10.0"`

Atomic, immutable state management (atoms, selectors, effects). **Use Charm for shared or local state** instead of ad-hoc variables when multiple listeners or components need to react.

---

## Require

```lua
local Charm = require(path.to.Packages.charm)
local atom = Charm.atom
local subscribe = Charm.subscribe
local effect = Charm.effect
local computed = Charm.computed
local batch = Charm.batch
local peek = Charm.peek
```

---

## Atom

Atoms hold a single value. Call with no args to read; call with a value or updater to write.

```lua
local nameAtom = atom("John")
local todosAtom = atom({})

-- Read
print(nameAtom())  -- "John"

-- Write (value)
nameAtom("Jane")

-- Write (updater function)
todosAtom(function(todos)
    todos = table.clone(todos)
    table.insert(todos, "Buy milk")
    return todos
end)
```

**Options:** `atom(initialState, { equals = function(a, b) return a == b end })` to customize equality.

---

## Subscribe

Listen to an atom or a selector. When the value changes, the listener runs with (newValue, previousValue). Returns a cleanup function.

```lua
local cleanup = subscribe(nameAtom, function(name, prevName)
    print(name)
end)
nameAtom("Jane")  -- prints "Jane"
cleanup()  -- stop listening
```

Selector (function that reads atoms) is memoized; subscription runs when any read atom changes.

```lua
local function uppercaseName()
    return string.upper(nameAtom())
end
subscribe(uppercaseName, function(name) print(name) end)
nameAtom("Jane")  -- prints "JANE"
```

---

## Effect

Run a callback that reads atoms; re-run when any of those atoms change. Return a cleanup function to run when the effect is removed or re-run.

```lua
local cleanup = effect(function()
    print(nameAtom())
    return function()
        print("Cleanup!")
    end
end)
```

To disconnect from inside the effect, use the `cleanup` argument:

```lua
effect(function(cleanup)
    if someCondition() then
        cleanup()
    end
end)
```

Use **peek(atom)** inside effect/computed to read an atom **without** subscribing (no re-run when it changes).

---

## Computed

Derive a read-only atom from other atoms. Result is memoized; recomputed only when dependencies change.

```lua
local todosAtom = atom({})
local uppercaseTodos = computed(function()
    local result = {}
    for i, todo in todosAtom() do
        result[i] = string.upper(todo)
    end
    return result
end)
```

---

## Batch

Apply multiple atom updates; listeners run once after the callback finishes.

```lua
batch(function()
    nameAtom("Jane")
    ageAtom(26)
end)
```

---

## Observe / Mapped

- **observe(atomOrSelector, factory)** – For each key in the atom’s table, call `factory(value, key)`. Factory can return a cleanup. Use for “per-key” side effects.
- **mapped(atomOrSelector, mapper)** – Transform keys/values into a new derived atom. Mapper returns (value, key) or nil to drop a key.

See [Charm README](https://github.com/littensy/charm) for full signatures.

---

## Debug

Set `_G.__DEV__ = true` before requiring Charm for stricter errors and remote-argument validation (turn off in production).

---

## With Janitor

Store subscription cleanups in a Janitor so they disconnect when your object/UI is destroyed:

```lua
local janitor = Janitor.new()
janitor:Add(subscribe(nameAtom, listener), true)
-- later: janitor:Cleanup()
```
