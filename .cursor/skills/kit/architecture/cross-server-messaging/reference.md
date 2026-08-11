# Cross-server messaging — reference

Payloads, MemoryStore claim pattern, and Open Cloud notes. Load when implementing, not for explain-only.

---

## Topic conventions

- Topic string: `1–80` chars; prefer stable names: `GlobalEvents`, `AdminAbuse`, `EconomyClaims`.
- One subscriber module per topic (or one router module with a typed `kind` field).
- Include a **schema version** and **messageId** (UUID / guid) on every publish.

```lua
-- Telemetry-friendly payload shape (server-only publish)
type GlobalEventPayload = {
	v: number, -- schema version
	messageId: string,
	kind: string, -- "SpawnEvent" | "Announce" | "GrantWave"
	issuedAt: number, -- os.time() or workspace:GetServerTimeNow()
	payload: { [string]: any },
}
```

---

## Subscribe lifecycle

- Subscribe in **server bootstrap** once per server (not per player unless topic is player-scoped).
- Hold `RBXScriptConnection` from `SubscribeAsync` in a **Janitor** (`@package-docs` → janitor) if the module can stop.
- Player-scoped topics (`player-<userId>`) must Disconnect on leave.

---

## Idempotency

MessagingService is **at-least-once-ish** in practice for design purposes — handlers must tolerate duplicates.

| Strategy | When |
|----------|------|
| Remember `messageId` in a short MemoryStore key | Event must run once per experience |
| Per-player claim key in MemoryStore | “First N” / one reward per player |
| DataStore flag after grant | Durable one-time cosmetics / titles |

---

## MemoryStore claim sketch

```lua
local MemoryStoreService = game:GetService("MemoryStoreService")
local claims = MemoryStoreService:GetHashMap("GlobalEventClaims")

local function tryClaim(messageId: string, ttlSeconds: number): boolean
	local ok, _ = pcall(function()
		claims:SetAsync(messageId, true, ttlSeconds)
	end)
	-- Prefer compare-and-set / update patterns when available for races;
	-- keep claim logic server-side and fail closed.
	return ok
end
```

Use sorted map / queue primitives when you need ordered winners or work queues — see Creator Hub Memory Stores docs.

---

## Admin publish paths

| Path | Notes |
|------|-------|
| Server admin remote | Gate with group rank / allowlist; rate-limit; log |
| Studio / Command Bar | Dev only |
| Open Cloud Messaging | External Discord bot / dashboard → live servers |

Never ship an ungated `FireServer("PublishGlobal", …)` for all players.

---

## Creator Dashboard vs engine

| Dashboard | Engine |
|-----------|--------|
| Data Stores Manager | `DataStoreService` |
| Extended Services | quota for MemoryStore / DataStore |
| Server Management | ops on live instances |
| — | **`MessagingService`** (script API; Open Cloud for external publish) |

---

## Grep aids

```text
rg "MessagingService|PublishAsync|SubscribeAsync" src --glob "*.luau"
rg "MemoryStoreService|GetHashMap|GetSortedMap|GetQueue" src --glob "*.luau"
```

---

## Pair with exploit checklist

When adding admin remotes that trigger publish:

- `@exploit-checklist` sections B (remotes), D (economy if grants), F (rate limits)
- Confirm no client-chosen grant amounts
