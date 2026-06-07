---
name: vfx-broadcast
description: >-
  [Luau][Roblox][VFX][Server] Who receives server-fired VFX remotes — FireAllClients vs FireClient.
  Use when adding/changing BattlePlayVfx, play_vfx remote dispatch, BattleSkillVfxClient listeners,
  or when the user asks broadcast VFX, who sees this effect, FireAllClients for skills.
  NOT for orchestrator tags/attrs (vfx-orchestrator-wiring) or battle target legality.
disable-model-invocation: true
---

# VFX broadcast (server → clients)

**Replication is the `RemoteEvent`, not `VfxManager`.** Each client runs `VfxManager.play` locally after receive.

**Doc:** `Devlog/Feature/VFX/VFXReaction.md`  
**After receive:** `@vfx-orchestrator-wiring`  
**Wire remotes:** `@remote-networking`  
**Helper:** `fireBattleSkillVfxToAllClients` in `src/server/Battle/BattleNetwork.luau`

## Defaults

| Effect kind | Server fire | Why |
|-------------|-------------|-----|
| Battle / world-anchored VFX | `FireAllClients` (+ named helper) | Witnesses see same anchored effect |
| HUD / hand / ScreenGui only | Local or `FireClient` | Others gain nothing |

## Exceptions (battle/world)

`FireClient` only with a short comment: spoiler/sensitive, or deliberate bandwidth tradeoff.

If unsure for world/battle: **broadcast all**, gate performer-only UX on client (`LocalPlayer`, `resolvedAllyUserId`) — do not `FireClient` just to skip work on other clients.

## Checklist

1. World-anchored + witnesses matter? → `FireAllClients`
2. HUD-only? → no broadcast
3. Payload uses server-approved anchors/ids only (not client gameplay truth)
4. Client listener calls `VfxManager.play` — not server-side orchestrator

## Anti-patterns

- `VfxManager.play` on server expecting replication
- `FireClient` for skill VFX when party/co-op must see it
- `FireAllClients` for private HUD feedback
