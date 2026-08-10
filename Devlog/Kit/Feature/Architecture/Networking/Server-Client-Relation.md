---
title: "Server–Client Relation"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/battle
packages:
  - charm
related:
  - "[[Kit/Feature/Game-Features-Package-Map]]"
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/package-docs/charm]]"
---
## Packages in use

> [!abstract]- charm
> **Why:** Shared-state doc — **`charm`** declared; not widely `require`d yet.

Index: **`[[Kit/Tooling/package-docs/charm]]`** · **`[[Kit/Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/charm]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# Server–Client Relation

> **Agents:** `@remote-networking`

Notes on how to make all players see the same thing and how client ↔ server communication works.

---

## Making everyone see the same thing

**One source of truth:** the server. Clients never tell each other directly; they all get updates from the server.

| Goal | Approach |
|------|----------|
| **Same world** (parts, models, etc.) | Server creates/updates/destroys Instances → Roblox replicates to all clients. |
| **Same effects** (VFX, sound, animation) | Server fires a RemoteEvent to all clients with the same args; each client runs the same logic. |
| **Same data** (scores, phase, options) | Server holds shared state (e.g. Charm); server pushes updates to clients via remotes or replicated instances. |

---

## How the client tells the server

The client **cannot** change server state directly. It sends a **request** via a **RemoteEvent** (or RemoteFunction).

1. **Create a RemoteEvent** in `ReplicatedStorage` (e.g. `UpdateScore`).
2. **Client:** when the player does the thing, call `remote:FireServer(...)` with any args the server needs.
3. **Server:** use `remote.OnServerEvent:Connect(function(player, ...) ... end)`; the server receives the `player` who fired and the args, then updates Charm or other state.

```lua
-- Client
remote:FireServer(amount)

-- Server
remote.OnServerEvent:Connect(function(player, amount)
    -- Only server can update shared state (e.g. Charm atom)
    scoreAtom(function(current) return current + (amount or 1) end)
    -- Then push new value to all clients (e.g. FireAllClients or FireClient loop)
end)
```

---

## Getting server state to all clients

- **Charm / custom state:** Server holds atoms; Charm does **not** auto-replicate. When the server updates an atom, it must **fire another RemoteEvent to all clients** (e.g. `FireAllClients(newValue)`) so each client updates its local atom or UI.
- **Instances:** Changes to the world (Parts, Models, etc.) on the server **replicate automatically** to all clients; no extra remotes needed for that.

---

## Summary

- **Client → Server:** `RemoteEvent:FireServer(...)` (client) and `OnServerEvent:Connect(function(player, ...) ... end)` (server).
- **Server → Clients:** `RemoteEvent:FireAllClients(...)` or `FireClient(player, ...)` in a loop; or rely on Instance replication for world changes.
- **Shared state (e.g. Charm):** Server is the authority; server updates state, then broadcasts to clients so everyone sees the same values.
