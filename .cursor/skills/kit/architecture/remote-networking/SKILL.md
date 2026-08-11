---
name: remote-networking
description: >-
  [Luau][Roblox][Networking] Client↔server remotes — intent on FireServer, server validates,
  FireAllClients/FireClient for pushes. Use when adding RemoteEvent/RemoteFunction, BattlePlayCard-style
  handlers, client input detection, typed Networker remotes, or when the user mentions remote,
  FireServer, replication, request response. NOT for module placement (shared-vs-server-security)
  or VFX witness broadcast defaults (vfx-broadcast). Pair with package-docs for Networker.
disable-model-invocation: true
---

# Remote networking

**Server is truth.** Clients send **intent**; server validates, mutates, then pushes results.

**Canonical docs:**
- `Devlog/Feature/Architecture/Server-Client-Relation.md` — basics
- `Devlog/Feature/Architecture/Client-Server-State-Remote.md` — client-detected input rule
- `Devlog/Feature/Architecture/Remote-Networking-Patterns.md` — typed remotes, middleware, invoke vs fire
- `Devlog/Tooling/package-docs/networker.md` / `@package-docs` — when using Networker package

**Repo chokepoint:** `src/server/Remotes/init.luau` — register new remotes here early.

---

## Direction rules

| Direction | Pattern | Payload |
|-----------|---------|---------|
| Client → server | `FireServer(intent…)` | IDs, targets, tokens — **not** tunable authority |
| Server → one client | `FireClient(player, snapshot…)` | UI/private feedback |
| Server → all clients | `FireAllClients(snapshot…)` | World/battle witnesses (see `@vfx-broadcast` for VFX) |
| World instances | Server mutates Instances | Roblox replicates — no extra remote for parts/models |

Charm/custom atoms: server updates locally, then **remote push** — Charm does not auto-replicate.

---

## Client-detected state (required)

When the **client** notices input/state the server must act on (jump, card play, switch):

- Client listens locally → **`RemoteEvent:FireServer()`**
- Server `OnServerEvent` → validate → apply

**Do not** rely on server hearing `Humanoid.StateChanged` / `Jumping` on the replicated character for authoritative actions — events can drop or lag.

---

## Fire vs invoke

| Use | When |
|-----|------|
| **RemoteEvent** (fire-and-forget) | High frequency, battle plays, movement intents, VFX triggers after server already decided |
| **RemoteFunction** (request/response) | Need immediate yes/no: purchases, `GetCoins`, loadout fetch |

Server handler always re-validates; never trust client pre-checks as authority (`@shared-vs-server-security`).

---

## Server handler checklist

1. Register remote in `Remotes/init.luau` (name stable, documented).
2. **Validate** player, session, profile readiness, cooldowns, ownership.
3. **Mutate** only server modules / session state.
4. **Push** snapshot or event to client(s) if UI/world must update.
5. Reject silently or with debug event — do not apply partial authority on bad payload.
6. Rate-limit or middleware-wrap hot remotes when needed (see Remote-Networking-Patterns).

---

## Typed remotes (Networker)

Prefer typed schemas when adopting Networker — wrong arity caught at dev time.  
This repo still uses plain `RemoteEvent` in many places; new battle/economy remotes should follow existing `Remotes/init` + handler module pattern unless migrating to Networker deliberately.

---

## Anti-patterns

- Client sends damage dealt, new balance, or “validated=true”
- Server applies gameplay because client’s shared module said OK
- Listening on replicated Humanoid for jump/input authority
- New remote without entry in `Remotes/init.luau`
- `RemoteFunction` for spammy per-frame actions
- Forgetting to push after server state change (UI stuck until next action)

---

## Handoffs

| Situation | Use |
|-----------|-----|
| What code lives in shared vs server | `@shared-vs-server-security` |
| Session/profile writer after remote mutates | `@session-profile-source-of-truth` |
| Battle/VFX who receives client events | `@vfx-broadcast` |
| Cross-feature payload roles | `@scope-layer-design` |
| Full exploit audit (PR / feature / release) | `@exploit-checklist` |
| Networker API details | `@package-docs` → `package-docs/networker.md` |

---

## Output format

```markdown
## Remote: …
- Direction: C→S | S→C | S→all
- Event vs Function: …
- Client sends (intent): …
- Server validates: …
- Server pushes: …

## Remotes/init entry
- yes/no + name
```
