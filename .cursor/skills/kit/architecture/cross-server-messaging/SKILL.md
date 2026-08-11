---
name: cross-server-messaging
description: >-
  [Luau][Roblox][Networking] Cross-server global events via MessagingService, MemoryStore claims, and DataStore
  durable grants — Fisch-style admin abuse / world events / who-gets-what. Use when adding MessagingService,
  PublishAsync/SubscribeAsync, global events, admin broadcast, MemoryStore locks, Open Cloud publish, or the
  user says cross-server, global server, admin abuse event. Canonical doc:
  Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Cross-Server-And-Lobby-Teleport.md. NOT for lobby↔match sticky return
  (@lobby-match-teleport) or client↔server remotes (@remote-networking). Pair @shared-vs-server-security.
disable-model-invocation: true
---

# Cross-server messaging

Make a **control plane** so all live experience servers can react to one event. There is no single global player host — use **MessagingService** to fan out, **MemoryStore** for short-lived shared claims, **DataStore** for durable grants.

**Canonical doc:** `Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Cross-Server-And-Lobby-Teleport.md` (Part A)  
**Deep patterns / payloads:** [reference.md](reference.md)

---

## When this skill applies

- Global world events, seasonal spawns, “admin abuse” tools
- Cross-server announcements or coordinated timers
- “Who already got this drop” across servers
- User mentions MessagingService, MemoryStore claims, Open Cloud publish to live servers

**Not this skill:** party lobby → match → return (`@lobby-match-teleport`); remotes inside one place (`@remote-networking`).

---

## Service pick

| Need | Service |
|------|---------|
| Notify every live server now | `MessagingService` |
| Live timer / claim lock / first-N / queue | `MemoryStoreService` |
| Permanent reward / inventory / one-time flag | `DataStoreService` / profile (`@data-service-profile`) |
| Quota bumps | Creator Dashboard → Extended Services (ops, not Luau) |

---

## Implementation checklist

Copy and track:

```
Cross-server:
- [ ] 1 — Topic + payload schema (versioned table)
- [ ] 2 — Server SubscribeAsync in bootstrap (one subscriber module)
- [ ] 3 — Publish path server-only (admin gate or Open Cloud)
- [ ] 4 — Local handler: validate → MemoryStore claim if needed → mutate → push clients
- [ ] 5 — Idempotency (ignore duplicate message ids / already-claimed)
- [ ] 6 — Rate / size limits respected; no client PublishAsync
- [ ] 7 — Devlog / Featurelist note if mocktest harness
```

### Placement

| Layer | Lives in |
|-------|----------|
| Subscribe + publish + claim | `src/server/**` only |
| Topic name constants / pure payload types | `src/shared` OK if no authority |
| Client UI reaction | remotes / replication after server decides |

Never let clients publish topics or write claim keys as truth (`@shared-vs-server-security`).

### Minimal shape

```lua
-- server bootstrap (concept)
local MessagingService = game:GetService("MessagingService")

MessagingService:SubscribeAsync("GlobalEvents", function(message)
	local data = message.Data
	-- validate schema + messageId idempotency
	-- optional MemoryStore claim
	-- apply local spawn / grant
	-- push to clients via existing remotes
end)
```

Publish only from:

- privileged server admin command / gated remote, or
- Open Cloud Messaging API (external admin tooling)

---

## Anti-patterns

- Client `PublishAsync` or “request global event” without server admin gate
- Treating MessagingService delivery as exactly-once (always design idempotent handlers)
- Putting grant tables / drop odds only in `src/shared`
- Using DataStore for hot per-second claim races (use MemoryStore, then persist)
- Confusing Creator Dashboard **Server Management** with the messaging API

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Sticky lobby / ReserveServer | `@lobby-match-teleport` |
| Client↔server remotes | `@remote-networking` |
| Profile grant persistence | `@data-service-profile`, `@session-profile-source-of-truth` |
| Exploit pass on admin remotes | `@exploit-checklist` |
| Packages | `@package-docs` (Janitor for Subscribe connections) |

---

## Invoke

`@cross-server-messaging` when enabling global events or cross-server admin tools.
