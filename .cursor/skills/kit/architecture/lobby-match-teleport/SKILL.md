---
name: lobby-match-teleport
description: >-
  [Luau][Roblox][Networking] Multi-place lobby→match→return using TeleportService, JobId sticky rejoin, and
  ReserveServer party runs — Doors / anime tower-defense style. Use when adding TeleportAsync, TeleportData,
  ServerInstanceId, ReserveServerAsync, ReservedServerAccessCode, same-lobby return, multi-place matchmaking,
  or the user says sticky lobby, return to friends server, private match room. Canonical doc:
  Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Cross-Server-And-Lobby-Teleport.md. NOT for MessagingService global events
  (@cross-server-messaging) or in-place remotes (@remote-networking). Pair @shared-vs-server-security.
disable-model-invocation: true
---

# Lobby ↔ match teleport

Keep a party together across places: leave lobby → play match → **return to the same lobby instance** as friends who stayed (or the reserved lobby). Plain `Teleport(placeId)` will **not** do that.

**Canonical doc:** `Devlog/Kit/Feature/Architecture/Multiplace-And-Scale/Cross-Server-And-Lobby-Teleport.md` (Part B)  
**TeleportData / options detail:** [reference.md](reference.md)

---

## When this skill applies

- Lobby place + match/run place under one experience
- Party private rooms (`ReserveServer`)
- “Return to the server my friends are still in”
- User mentions JobId, `TeleportToPlaceInstance`, `TeleportOptions.ServerInstanceId`

**Not this skill:** cross-server global events (`@cross-server-messaging`); same-place folder “rooms” with no teleport (document as same-place if that is the choice).

---

## Core rules

1. **Capture** lobby identity before leaving: `game.JobId`, `game.PlaceId`, party id.
2. **Pass** them in TeleportData to the match place.
3. **Return** with `TeleportOptions.ServerInstanceId = savedLobbyJobId` (or reserved lobby access code).
4. **Match instances** for private parties: `ReserveServerAsync(matchPlaceId)` + `ReservedServerAccessCode`.
5. Teleport **from the server** (`TeleportAsync`); do not trust client-supplied JobId without party/session validation.

---

## Implementation checklist

```
Lobby-match teleport:
- [ ] 1 — Places exist (Lobby + Match) in Creator Dashboard → Places
- [ ] 2 — TeleportData schema (lobbyPlaceId, lobbyJobId, partyId, matchAccessCode?)
- [ ] 3 — Lobby start: optional ReserveServer for match; TeleportAsync party
- [ ] 4 — Match reads GetJoinData / teleport data on server; stores return target
- [ ] 5 — Match end: TeleportAsync back with ServerInstanceId = lobbyJobId
- [ ] 6 — Fallback if JobId dead (lobby shut down) → public lobby or re-reserve
- [ ] 7 — Studio note: JobId empty in Studio — verify in live/private server
- [ ] 8 — Soft player-cap on lobby if many parties return at once
```

### Placement

| Concern | Where |
|---------|--------|
| ReserveServer / TeleportAsync | `src/server/**` |
| TeleportData type constants | `src/shared` OK |
| Client “Start” button | remote intent → server teleports |

---

## Minimal sticky return

```lua
-- Leaving lobby (server)
local options = Instance.new("TeleportOptions")
options:SetTeleportData({
	v = 1,
	lobbyPlaceId = game.PlaceId,
	lobbyJobId = game.JobId,
	partyId = partyId,
})
-- If private match:
-- options.ReservedServerAccessCode = accessCode
TeleportService:TeleportAsync(matchPlaceId, players, options)

-- Returning from match (server)
local returnOptions = Instance.new("TeleportOptions")
returnOptions.ServerInstanceId = savedLobbyJobId
TeleportService:TeleportAsync(lobbyPlaceId, players, returnOptions)
```

---

## Pattern pick

| Pattern | Use when |
|---------|----------|
| **A — Public lobby + JobId return** | Social hub; friends can stay behind |
| **B — Reserved match** | Private Doors/TD run; only party joins match |
| **C — Reserved lobby + reserved match** | Strict party isolation end-to-end |
| **Same-place rooms** | No multi-place; skip TeleportService |

---

## Anti-patterns

- `Teleport(lobbyPlaceId)` with no JobId / reserved code expecting friend reunion
- Trusting client-sent JobId without verifying party membership / session
- Forgetting fallback when lobby JobId is gone
- Assuming Studio playtests sticky JobId correctly
- Putting teleport authority or reserve codes in client-only modules

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Global events across all servers | `@cross-server-messaging` |
| Start-match remotes | `@remote-networking` |
| Party profile / loadout into match | `@session-profile-source-of-truth` |
| Exploit pass on teleport remotes | `@exploit-checklist` |

---

## Invoke

`@lobby-match-teleport` when enabling multi-place lobby/match flow or sticky return.
