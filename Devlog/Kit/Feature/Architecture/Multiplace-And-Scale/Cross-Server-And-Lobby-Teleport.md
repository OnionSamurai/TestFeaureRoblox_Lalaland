---
title: "Cross-Server Messaging & Lobby↔Match Teleport"
date: 2026-07-22
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
  - game/multiplace
related:
  - "[[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]]"
  - "[[Kit/Feature/Architecture/Networking/Server-Client-Relation]]"
  - "[[Kit/Feature/Architecture/Data-And-Profile/Data-Storage-Design]]"
  - "[[Kit/Guideline/Guideline-Skills-Registry]]"
  - "[[Kit/Feature/README]]"
---

# Cross-Server Messaging & Lobby↔Match Teleport

> **Agents:** `@cross-server-messaging` for global events / admin broadcast / “who gets what”.  
> `@lobby-match-teleport` for lobby → match → return to the **same** lobby as friends.  
> Pair `@remote-networking` for client↔server remotes inside one place; `@shared-vs-server-security` for authority.

Two different problems. Do not mix them:

| Need | Roblox surface | Skill |
|------|----------------|--------|
| Broadcast to **all live servers** (Fisch-style events, admin abuse) | `MessagingService` (+ MemoryStore / DataStore) | `@cross-server-messaging` |
| Party leaves lobby, plays a run, **returns to same lobby instance** | `TeleportService` + `JobId` / reserved servers | `@lobby-match-teleport` |

Creator Dashboard **Configure** pages (Places, Data Stores Manager, Extended Services, Server Management) are **ops / quotas / places**. They are not the Luau APIs. The engine services are what you call from scripts.

---

## Part A — Global cross-server control

### Mental model

There is no single “global game server” that hosts every player. Live experience servers are many. What feels global is a **control plane**:

```text
Admin / scheduler / Open Cloud
        │
        ▼
 MessagingService topic   ← PublishAsync
        │
   ┌────┼────┐
   ▼    ▼    ▼
ServerA ServerB ServerC   ← SubscribeAsync → local spawn / grant
```

### Service roles

| Service | Use for |
|---------|---------|
| **MessagingService** | Fire-and-forget events to all subscribed servers (“spawn meteor”, “admin event start”) |
| **MemoryStoreService** | Short-lived shared state (timers, claim locks, queues, “first N winners”) |
| **DataStoreService** | Durable “who already got X”, permanent grants, audit |

### When to use which

| Goal | Prefer |
|------|--------|
| Announce / spawn now on every server | MessagingService |
| Race / claim / live counter across servers | MemoryStore (+ message to notify) |
| Permanent inventory / one-time reward | DataStore (server-validated grant) |
| Raise MemoryStore / DataStore quotas | Creator Dashboard → **Extended Services** |
| Inspect / kick live instances | Creator Dashboard → **Server Management** |

### Security (non-negotiable)

- Clients never call `PublishAsync` / never write MemoryStore claim keys as authority.
- Admin publish paths are server-only (Studio command, privileged remote with admin gate, or Open Cloud).
- “Who gets what” is decided and locked on the **server** using MemoryStore/DataStore, then pushed to clients via remotes / replication.

---

## Part B — Sticky lobby after a match (Doors / anime TD)

### Why plain teleport fails

```text
Teleport(lobbyPlaceId)  →  Roblox matchmaker  →  any open lobby
```

Friends who stayed behind keep their `game.JobId`. Returners without that id land elsewhere.

### Sticky return

Every running server has `game.JobId`. Save it when leaving the lobby; pass it as TeleportData; on match end teleport back with `TeleportOptions.ServerInstanceId` (or `TeleportToPlaceInstance`).

```text
Lobby (JobId = abc)
   │  TeleportAsync → match place
   │  TeleportData = { lobbyPlaceId, lobbyJobId = "abc", partyId… }
   ▼
Match place (often reserved)
   │  finish
   ▼
TeleportAsync(lobbyPlaceId) + ServerInstanceId = "abc"
```

### Reserved match servers

For private party runs (Doors room, TD match):

1. Lobby calls `TeleportService:ReserveServerAsync(matchPlaceId)` → access code.
2. Teleport the party with `ReservedServerAccessCode`.
3. On finish, return using saved **lobby** JobId (or lobby reserved code if the lobby itself was reserved).

### Failure cases

| Case | Behavior |
|------|----------|
| Lobby still alive | JobId return reunites party |
| Lobby shut down (empty) | JobId invalid → fall back to public lobby or re-reserve |
| Studio play | `JobId` is empty — test sticky return in a published experience |

### Same-place alternative

Some games never teleport: lobby + run folders in one place. Simpler, but weaker place settings / player caps. Prefer multi-place + JobId when match maps need their own place.

---

## Places layout (typical)

Creator Dashboard → **Configure → Places** (experience can have many places):

| Place | Role |
|-------|------|
| Lobby | Public social hub; source of JobId |
| Match / Run | Often reserved; receives TeleportData |
| (Optional) Admin | Private publish tools — not required if using Open Cloud |

---

## Implement when ready

1. **Global events** → follow `@cross-server-messaging` checklist; start with one topic + subscriber bootstrap.
2. **Lobby↔match** → follow `@lobby-match-teleport` checklist; wire TeleportData schema first, then ReserveServer for match.
3. Do not put MessagingService or Teleport authority in `src/shared` client-reachable modules (`@shared-vs-server-security`).

---

## Related

- Client↔server remotes inside one place: [[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]] · `@remote-networking`
- Persistence patterns: [[Kit/Feature/Architecture/Data-And-Profile/Data-Storage-Design]] · `@data-service-profile`
- Skills inventory: [[Kit/Guideline/Guideline-Skills-Registry]]
