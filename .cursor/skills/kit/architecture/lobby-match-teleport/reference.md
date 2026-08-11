# Lobby ↔ match teleport — reference

TeleportData schema, TeleportOptions combinations, and failure handling. Load when implementing.

---

## TeleportData schema (suggested)

```lua
export type LobbyMatchTeleportData = {
	v: number,
	lobbyPlaceId: number,
	lobbyJobId: string,
	partyId: string?,
	matchPurpose: string?, -- "DoorsRun" | "TdWave" | …
}
```

**Read on arrival (server):**

```lua
local joinData = player:GetJoinData()
local teleportData = joinData and joinData.TeleportData
```

Client may also read `TeleportService:GetLocalPlayerTeleportData()` for UI only — **server** must re-read and store the return target for the session; do not trust a later client echo of JobId.

---

## TeleportOptions cheat sheet

| Goal | Set on `TeleportOptions` |
|------|---------------------------|
| Join specific public instance | `ServerInstanceId = jobId` |
| Create + join new reserved server | `ShouldReserveServer = true` |
| Join existing reserved server | `ReservedServerAccessCode = code` |
| Pass return info | `:SetTeleportData(table)` |

Do **not** combine incompatible fields (see Creator Hub TeleportOptions — reserved code vs ShouldReserveServer vs ServerInstanceId rules).

**APIs:** prefer `TeleportService:TeleportAsync(placeId, players, options)`. Older: `TeleportToPlaceInstance`, `TeleportToPrivateServer`.

---

## Lobby start sequence

1. Validate party (host, ready, size ≤ match max players).
2. Optionally `ReserveServerAsync(matchPlaceId)` → `accessCode`, `privateServerId`.
3. Build TeleportData with **current** `game.PlaceId` + `game.JobId`.
4. `TeleportAsync(matchPlaceId, partyPlayers, options)`.
5. Keep reserved access code only on server / MemoryStore if late joiners must follow.

---

## Match end sequence

1. Load saved `lobbyPlaceId` + `lobbyJobId` from server session (from join TeleportData).
2. Set `ServerInstanceId` (or lobby reserved access code).
3. `TeleportAsync` whole party (or survivors).
4. On teleport failure / invalid instance → fallback place without ServerInstanceId, or show “lobby closed” and teleport to default lobby place.

---

## Failure matrix

| Failure | Mitigation |
|---------|------------|
| Lobby empty and shut down | Fallback public lobby; notify party |
| Match reserve failed | Retry once; abort start with UI error |
| Player disconnect mid-match | Store party return target in MemoryStore keyed by partyId for late finishers |
| Soft-moderation / teleport restrictions | Catch TeleportAsync errors; do not soft-lock in match place |

---

## Places setup (Creator Dashboard)

Configure → **Places**:

- Lobby place: higher max players; social
- Match place: lower max players; match settings / reserved-friendly

**Custom Matchmaking** (dashboard) is optional Roblox matchmaking config — still use JobId/ReserveServer for sticky party return unless you deliberately adopt that product path.

---

## Grep aids

```text
rg "TeleportService|TeleportAsync|ReserveServer|ServerInstanceId|TeleportData" src --glob "*.luau"
rg "GetJoinData|GetLocalPlayerTeleportData" src --glob "*.luau"
```

---

## Security notes

- Client may request “start match” / “return to lobby” — server decides destination and options.
- Never accept arbitrary `placeId` + `jobId` from the client without allowlisting places and verifying party session.
- Reserve access codes are secrets for that match — do not replicate to all clients in the experience unnecessarily.
