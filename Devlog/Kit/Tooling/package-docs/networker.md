# Networker

**Package:** `l3g5nd/networker` @ 4.1.8  
**Wally:** `networker = "l3g5nd/networker@4.1.8"`

Networking library for Roblox: type-safe remote wrappers and request/response or event patterns.

---

## Require

```lua
local Networker = require(path.to.Packages.networker)
```

Server and client use the same require; the module resolves to ServerRemote or ClientRemote based on `RunService:IsServer()`.

---

## API (conceptual)

- **Networker.new(remoteEvent | remoteFunction, options?)** – Create a remote wrapper. Options may include middleware, serialization, or type info.
- **Networker.DropMiddleware** – Utility for middleware.
- **Networker.symbol** – For unique keys (e.g. type markers).

Exact API (method names, options) may vary; check the package source under `Packages/_Index/l3g5nd_networker@4.1.8/networker/src/`:

- **ServerRemote.lua** – Server-side API.
- **ClientRemote.lua** – Client-side API.
- **init.lua** – Exposes `new` and symbol.

Use for:

- Firing events server ↔ client.
- Invoking remote functions (request/response).
- Middleware (logging, validation, serialization).

---

## With Janitor

If you register listeners or hold references to remotes, clean them up when the system is destroyed (e.g. character death, UI closed) using Janitor.
