# Promise

**Package:** `qualadore/promise` @ 4.0.0  
**Wally:** `promise = "qualadore/promise@4.0.0"`

Promise/A+ style async API for Roblox Lua. Use for composable async work, cancellation, and avoiding accidental yields.

---

## Require

```lua
local Promise = require(path.to.Packages.promise)
```

---

## Create

```lua
local p = Promise.new(function(resolve, reject, onCancel)
    -- Call resolve(value) or reject(err)
    -- Optionally use onCancel(function() ... end) for cleanup
end)
```

Helpers:

- **Promise.resolve(value)** – Resolved promise.
- **Promise.reject(err)** – Rejected promise.
- **Promise.delay(seconds)** – Resolves after delay.
- **Promise.try(fn)** – Run fn; resolve with return value or reject with error.
- **Promise.all(promises)** – Resolve when all resolve; reject on first reject.
- **Promise.allSettled(promises)** – Resolve when all settle (each { status, value/reason }).
- **Promise.race(promises)** – Resolve/reject with first result.

---

## Chain

- **:andThen(onFulfilled?, onRejected?)** – New promise from result.
- **:catch(onRejected)** – Handle rejection.
- **:finally(callback)** – Run on resolve or reject.
- **:await()** – Yield until settled; returns values or throws.

---

## Cancel

- **:cancel()** – Cancel if the promise supports it (e.g. created with onCancel).
- **Promise.is(p)** – Whether value is a Promise.

---

## With Janitor

Janitor can track promises and cancel them on cleanup:

```lua
local janitor = Janitor.new()
janitor:AddPromise(Promise.delay(10):andThen(...):catch(...))
-- On janitor:Cleanup(), the delay promise is cancelled
```

Use the Promise implementation that Janitor expects (typed-promise compatible); this project uses `qualadore/promise`.
