---
name: data-service-profile
description: >-
  [Luau][Roblox][ProfileService] Player data — one profile, per-type modules, DataService write gate,
  readiness races, offline global updates. Use when adding Coins/Inventory/Battle save fields, profile
  template, GetCoins-style remotes, onProfileLoaded, or join-time stale UI. Broader than
  session-profile-source-of-truth (battle session drift). Read DataService + Data-Storage-Design +
  Dataservice-race-condition docs. NOT for battle card effects (skill-effect-pipeline).
disable-model-invocation: true
---

# Data service & profile

**One profile per player.** Feature modules call a **write gate** — do not scatter `profile.Data` writes.

**Canonical docs:**
- `Devlog/Feature/Architecture/Data-Storage-Design.md` — one profile, modules per data type
- `Devlog/Feature/Architecture/DataService.md` — mutation API, idempotency, offline queue
- `Devlog/Feature/Architecture/Dataservice-race-condition.md` — join readiness races

**Battle session mirror (narrow):** `@session-profile-source-of-truth`  
**Remotes:** `@remote-networking` · **Placement:** `@shared-vs-server-security`

**Repo today:** `src/server/bootstrap/Core/ProfileService.luau`, `bootstrap/Economy/Coin.luau`, `Profiles[player]`.

---

## Core rules

| Do | Don't |
|----|-------|
| One `LoadProfileAsync` per join | Multiple DataStore keys per player |
| Module per data type (Coin, Inventory, …) | One god script for all persistence |
| All writes through service/gate APIs | Feature code patching `profile.Data` ad hoc |
| Server authoritative values | Client-sent coin totals trusted |
| `DataVersion` + migrations | Silent schema drift |

---

## Module contract (per data type)

Each bootstrap module exposes:

- `start(Profiles)` — wire remotes
- `onProfileLoaded(player, profile)` — initial push to client
- `onPlayerRemoving(player)` — clear per-player cache

ProfileService orchestrates load → `onProfileLoaded` → feature `start` order.

---

## Write path (every mutation)

1. Resolve `Profiles[player]` (wait if needed — bounded)
2. Validate input types/ranges
3. Idempotency `opId` when replay possible
4. Apply to `profile.Data`
5. Audit log (before/delta/after)
6. Push client update (`FireClient` / snapshot remote)
7. Return `{ ok = true, … }` or `{ ok = false, code = "…" }` — never silent fail

---

## Readiness / race prevention

**Symptom:** UI shows `0` at join, correct after first action.

**Rules:**
- Server getters: **do not** return business fallback (`0`) before profile ready — use `nil` + timeout
- Client UI: loading placeholder (`"..."`) not fake `0`
- Cache last confirmed value; apply when label exists
- Mutations only after `Profiles[player]` registered

See `Dataservice-race-condition.md` for Coin fix pattern.

---

## Online vs offline

- **Online:** mutate `Profiles[player].Data` immediately + push client
- **Offline:** `GlobalUpdateProfileAsync` with `{ opId, kind, payload }`; on load skip if `ProcessedOps[opId]`

---

## Adding a new persisted field

1. Add default to profile template / `Reconcile`
2. Bump `DataVersion` if migration needed
3. Create or extend feature module + DataService API
4. Register remotes in `Remotes/init.luau`
5. Wire `onProfileLoaded` initial sync
6. Client: loading state until first confirmed snapshot

---

## Anti-patterns

- `GetX` returns `0` when profile still loading
- Client default displays real business zero while loading
- Direct `profile.Data.Coins += n` in random handlers
- No `opId` on purchasable/retryable actions
- Charm/client atom as authority without server push

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Active summon vs profile after battle | `@session-profile-source-of-truth` |
| Remote wiring | `@remote-networking` |
| ProfileService package API | `@package-docs` → profileservice |
