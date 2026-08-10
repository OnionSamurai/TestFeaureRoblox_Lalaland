---
title: "Client-to-Server State: Always Use RemoteEvent"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
packages: []
related:
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]]"
  - "[[Kit/Feature/Architecture/Networking/Server-Client-Relation]]"
---
# Client-to-Server State: Always Use RemoteEvent

> **Agents:** `@remote-networking`

When the client detects a state change (e.g. jump, input, local event) that the server must know about, **always use a RemoteEvent**. Never rely on server-side Humanoid state replication alone.

---

## Rule

| Do | Don't |
|----|-------|
| Client detects state (e.g. `Humanoid.Jumping`, `StateChanged`) → `RemoteEvent:FireServer()` | Server listens to `Humanoid.Jumping` or `StateChanged` on replicated Humanoid |
| Server handles `OnServerEvent` and processes the request | Server assumes Humanoid state replication is reliable |

---

## Why

- **Humanoid state replication** from client to server can drop or lag. The server may never receive some events.
- **RemoteEvent** is reliable. If the client fires, the server receives it.
- Client-side detection is authoritative for player input.

---

## Pattern

```
Client: Listen to local state → RemoteEvent:FireServer()
Server: OnServerEvent:Connect → process request
```

See also: [Remote-Networking-Patterns.md](Remote-Networking-Patterns.md), [Server-Client-Relation.md](Server-Client-Relation.md) — wikilinks: `[[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]]`, `[[Kit/Feature/Architecture/Networking/Server-Client-Relation]]`
