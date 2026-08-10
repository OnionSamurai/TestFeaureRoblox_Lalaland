---
title: "DataService: Client-Server Data Management Practice"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
packages:
  - charm
  - janitor
  - profileservice
  - sift
  - signalplus
related:
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/package-docs/charm]]"
  - "[[Kit/Tooling/package-docs/janitor]]"
  - "[[Kit/Tooling/package-docs/profileservice]]"
  - "[[Kit/Tooling/package-docs/sift]]"
  - "[[Kit/Tooling/package-docs/signalplus]]"
  - "[[Kit/Feature/Architecture/Data-And-Profile/Data-Storage-Design]]"
---

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/charm]] · [[Kit/Tooling/package-docs/janitor]] · [[Kit/Tooling/package-docs/profileservice]] · [[Kit/Tooling/package-docs/sift]] · [[Kit/Tooling/package-docs/signalplus]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# DataService: Client-Server Data Management Practice

> **Agents:** `@data-service-profile` — profile + write gate + races; session battle mirror: `@session-profile-source-of-truth`.

Use a single **DataService** as the write/read gate for all player data mutations.

---

## Goal

- Keep server authoritative.
- Make online and offline edits safe.
- Prevent duplicate rewards/writes.
- Make bugs observable with audit logs and clear error codes.

---

## Architecture Baseline

```text
server/Main.server.luau
  -> bootstrap/Core/ProfileService.luau   # load/release profile sessions
  -> services/DataService.luau            # single mutation/read API
  -> services/CoinService.luau            # feature logic, calls DataService only
  -> services/InventoryService.luau       # feature logic, calls DataService only
  -> Remotes/init.luau                    # networking contracts only

client/Main.client.luau
  -> bootstrap/*                          # input + rendering only (no authority)
```

Rule: feature modules never write `profile.Data` directly.  
They call DataService APIs (e.g. `AddCoins`, `SpendCoins`, `SetFlag`).

---

## Data Schema (Versioned)

```lua
{
    DataVersion = 1,
    Currencies = {
        Coins = 0,
        Gems = 0,
    },
    Inventory = {
        Items = {}, -- itemId -> count
    },
    Progress = {
        Level = 1,
        XP = 0,
    },
    ProcessedOps = {}, -- [opId] = unixTimestamp
}
```

- `DataVersion` supports migrations (`v1 -> v2 -> v3`).
- `ProcessedOps` enables idempotent write handling.

---

## Lifecycle Flow

1. Player joins -> `LoadProfileAsync("Player_" .. userId)`.
2. `Reconcile()` defaults.
3. Run migrations until latest `DataVersion`.
4. Register `Profiles[player] = profile`.
5. Mark player data-ready.
6. Push initial state (snapshot or field updates).
7. On leave/shutdown, release profile cleanly.

---

## Write Path Standard (Must Follow)

For every mutation API:

1. Resolve profile.
2. Validate input types/ranges.
3. Authorize caller (if admin/sensitive).
4. Idempotency check (`opId`).
5. Apply mutation.
6. Append audit event.
7. Emit client update.
8. Return structured result.

Result pattern:

```lua
{ ok = true, value = 1200 }
{ ok = false, code = "INSUFFICIENT_FUNDS" }
```

Never silently fail.

---

## Online vs Offline Mutation Strategy

## Online player (active session)

- Apply immediately to `Profiles[player].Data`.
- Push update to client right away.
- Record same `opId` in `ProcessedOps`.

## Offline player

- Queue with `ProfileStore:GlobalUpdateProfileAsync(profileKey, callback)`.
- Store operation payload: `{ opId, kind, amount/value, reason, by, at }`.
- On load, consume pending updates:
  - skip if `ProcessedOps[opId]` exists
  - apply once
  - mark processed
  - lock/clear global update entry

This gives immediate online response and safe deferred offline handling.

---

## Networking Contracts

- `RemoteEvent`: client intent or server push updates.
- `RemoteFunction`: request-response reads.
- Validate all remote payloads on server.
- Rate-limit spammy remotes (input, admin, purchases).

Client is never authoritative for currency values.

---

## Package Usage by Step

Use project-priority packages first:

1. **ProfileService** (`ServerPackages/profileservice`)
   - Profile load/release/reconcile/session lock
   - Global updates for offline operations
2. **Janitor**
   - Per-player/per-UI cleanup of connections/instances/threads
   - Link cleanup to lifecycle owner
3. **Charm**
   - Client reactive state atoms/selectors for coin/inventory display
   - Prefer over ad-hoc local state when multiple consumers exist
4. **Sift**
   - Unique sets (`ProcessedOps` windows, tags, unique ID sets)
5. **Signal Plus**
   - Internal server events between services (decoupled architecture)
   - Clean connections with Janitor

See package docs (vault `Devlog/` wikilinks):
- `[[Kit/Tooling/package-docs/CONVENTIONS]]`
- `[[Kit/Tooling/package-docs/profileservice]]` · `[[Kit/Tooling/package-docs/janitor]]` · `[[Kit/Tooling/package-docs/charm]]` · `[[Kit/Tooling/package-docs/sift]]` · `[[Kit/Tooling/package-docs/signalplus]]`

---

## Observability

Log every money mutation with:

- `playerUserId`
- `opId`
- `before`, `delta`, `after`
- `reason`, `source`
- `timestamp`

Track counters:

- profile load success/fail
- mutation success/fail
- save retries
- offline updates queued/applied

---

## Reliability Rules

- Implement `BindToClose` release flow.
- Use retry/backoff for transient failures.
- No silent catches: return error codes and log context.
- Fail closed for security-sensitive writes.

---

## Testing Strategy

- Unit: validation, clamp, idempotency, migration steps.
- Integration: join -> mutate -> leave -> rejoin persistence.
- Offline integration: queue global update -> join -> apply exactly once.
- Security: malformed remotes, unauthorized admin requests.

---

## Production Checklist

- [ ] All writes go through DataService.
- [ ] Input validated and clamped.
- [ ] Server authoritative; client untrusted.
- [ ] `opId` used where replay/retry can happen.
- [ ] Audit entry emitted for mutations.
- [ ] Client receives update after successful write.
- [ ] Structured error result on failure.
- [ ] Migration impact reviewed.
- [ ] Tests cover success + failure paths.
- [ ] Offline path uses global updates.

