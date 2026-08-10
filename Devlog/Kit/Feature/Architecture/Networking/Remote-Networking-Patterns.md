---
title: "Remote Networking Patterns (Pro)"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/battle
packages:
  - networker
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/package-docs/networker]]"
---
## Packages in use

> [!abstract]- networker
> **Why:** Typed remotes — **`networker`** in `wally.toml`.

Index: **`[[Kit/Tooling/package-docs/networker]]`** · **`[[Kit/Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/networker]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# Remote Networking Patterns (Pro)

> **Agents:** `@remote-networking` — remote checklist; pair **[[Kit/Feature/Architecture/Networking/Client-Server-State-Remote]]** and **[[Kit/Feature/Architecture/Networking/Server-Client-Relation]]**.

Notes on typed remotes, middleware, and request/response patterns for client-server communication.

---

## 1. Typed Remotes

**What:** Remotes enforce the shape of data sent and received.

**Without types (plain Roblox):**
```lua
remote:FireServer("jump")
remote:FireServer(123, { x = 1 })  -- Server has to guess
```

**With types (e.g. BridgeNet, Networker):**
```lua
-- Define schema: "Jump" expects no args, "Move" expects Vector3
remote:Fire("Jump")           -- OK
remote:Fire("Move", pos)      -- OK if pos is Vector3
remote:Fire("Jump", 123)      -- Error: Jump takes no args
```

**Why:** Catch errors early, clearer contracts, better editor support.

---

## 2. Middleware (Validation, Logging)

**What:** Code that runs before the main handler. Validates, logs, or short-circuits.

**Without middleware:**
```lua
remote.OnServerEvent:Connect(function(player)
    if not player.Character then return end
    if not Profiles[player] then return end
    -- ... 20 more checks ...
    tryGrantJump(player)
end)
```

**With middleware:**
```lua
local function requireCharacter(next)
    return function(player, ...)
        if not player.Character then return end
        next(player, ...)
    end
end

local function requireProfile(next)
    return function(player, ...)
        if not Profiles[player] then return end
        next(player, ...)
    end
end

local handler = requireProfile(requireCharacter(tryGrantJump))
remote.OnServerEvent:Connect(handler)
```

**Common uses:** Validation, logging, rate limiting, auth.

---

## 3. Request/Response Patterns

**What:** Client sends a request and waits for a specific response.

**Fire-and-forget (RemoteEvent):**
```lua
-- Client: fire and hope
jumpForCoins:FireServer()
-- No idea if it worked until CoinsUpdated arrives
```

**Request/response (RemoteFunction or library):**
```lua
-- Client: ask and get answer
local granted, newTotal = jumpForCoins:InvokeServer()
if granted then
    updateUI(newTotal)
else
    showCooldownMessage()
end

-- Server: return result
jumpForCoins.OnServerInvoke = function(player)
    local granted, coins = tryGrantJump(player)
    return granted, coins
end
```

**When to use:**
- **Fire-and-forget:** Jump rewards, movement, high-frequency actions.
- **Request/response:** Purchases, critical actions where you need immediate yes/no.

---

## Summary

| Concept | Meaning |
|---------|---------|
| **Typed remotes** | Enforced schemas for remote args and return values |
| **Middleware** | Reusable steps (validation, logging) that run before the main handler |
| **Request/response** | Client sends request and waits for a direct response from the server |

---

## See Also

- [Remote-Batch-Overhead.md](Remote-Batch-Overhead.md) — Multi-entity pack / Unreliable chunk — `[[Kit/Feature/Architecture/Networking/Remote-Batch-Overhead]]` · `@remote-batch-overhead`
- [Client-Server-State-Remote.md](Client-Server-State-Remote.md) — Always use RemoteEvent for client-detected state
- [Server-Client-Relation.md](../Tuts/Server-Client-Relation.md) — Client-server basics
