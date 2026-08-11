---
name: session-profile-source-of-truth
description: >-
  [Luau][Roblox][Battle/Profile sync] Aligns runtime session state (e.g. `BattleSession.activeSummonEntityId`)
  with persistent profile fields (e.g. `profile.Data.Battle.activeSummonId`) using one writer + mirrors,
  one chokepoint for every code path that changes the value, and an explicit boundary policy on session
  enter/exit. Use when a feature has "runs fine in battle but wrong after exit", "UI lags until next
  manual action", "F switch works but KO auto-promote doesn't", or "two stores hold the same concept and
  drift". NOT for pure render bugs unrelated to authoritative state; NOT for save format / ProfileService
  versioning—escalate those separately.
disable-model-invocation: true
---

# Session ↔ Profile single source of truth

Use this skill when a piece of game state (active summon, equipped item, energy bucket, etc.) exists in
both a **runtime session** and the **persistent profile**, and the two have drifted.

Primary references:
- `@data-service-profile` — broader profile/persistence (this skill = session↔profile mirror only)
- `src/server/Battle/BattleSession.luau` — runtime session writer
- `src/server/Battle/Summon/SummonEquipService.luau` — chokepoint pattern (every active-summon change)
- `src/server/Battle/PlayerBattleParticipantState.luau` — boundary persist (`persistSummonBeltAfterSessionEnds`)
- `src/server/bootstrap/Summon/SummonRosterSync.luau` — mirror push to client
- `Devlog/Feature/CoreLog/Summon-Roster-Switching-Rules.md` — design contract for active vs bench

## Core model

For any state that lives in both layers, declare these three roles explicitly:

| Role | What it is | In the summon example |
|------|-----------|----------------------|
| **Writer** | The one component that owns the live value during its scope | `BattleSession.activeSummonEntityId` (in battle) |
| **Mirror** | Persistent field updated every time the writer changes | `profile.Data.Battle.activeSummonId` |
| **Boundary policy** | Rule on entering / exiting the writer's scope | `persistSummonBeltAfterSessionEnds` keeps session active when still alive |

Anti-pattern: "two writers, intermittent copying." Always one writer per scope.

## Three rules (apply in order)

1. **One writer per scope.** While the session exists, it owns the value. The profile field is downstream.
2. **One chokepoint mirrors every change.** Every code path that changes the writer (manual input, AI
   auto-action, scripted dev command) must go through a single function that fans out the mirror.
3. **Explicit boundary policy.** On session start: load profile → session. On session end: persist
   session → profile (preserve, do **not** reset unless the value is invalid).

## Symptom decoder

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| "Correct in battle, reverts after exit" | Boundary on exit resets profile from defaults instead of session | Update boundary persist to copy session final value |
| "Manual switch fine, auto-action lags" | Two code paths change writer; only one updates mirror | Move mirror call into shared chokepoint they both use |
| "UI shows stale state mid-fight" | Mirror exists but no `push` to client | Mirror function must also push roster/state remote |
| "Only cycles 2 of N options" | Cycle algorithm walks a derived list (e.g. bench) that excludes the active one | Cycle full roster order, not the subset |
| "Two systems disagree which is canonical" | No declared writer for the current scope | Pick one writer per scope; treat the other as mirror |

## Chokepoint pattern

Lift the mirror into the single function that **all** writer-change paths call. Example shape:

```lua
function Service.trySwitchActive(session, targetId, ...): Result
    local result = session:applyChange(targetId, ...)
    if result.ok then
        mirrorSessionToProfile(session)  -- writes profile field + pushes sync remote
    end
    return result
end
```

Then every caller (manual input remote, auto-action service, dev mocktest) goes through `Service.trySwitchActive`.
Do **not** duplicate the mirror at each call site — it will drift.

Lazy-require any modules that would cycle (`ProfileService → RosterSync → …`) inside the mirror function;
match existing patterns in `SummonRosterSync.luau`.

## Boundary policy template

On session end:

1. Copy live runtime values onto the profile (HP, position-in-list, etc.).
2. For the active/selected field: **prefer session's final value** when still valid; only fall back to a
   default picker (e.g. "first alive slot") when the session value is missing or invalid.
3. Push the sync remote once after persistence so the overworld UI catches up immediately.

## Audit checklist (before declaring done)

- [ ] Writer identified for **each scope** (in-session writer, out-of-session writer).
- [ ] Single chokepoint function used by **all** writer-change paths (list them explicitly).
- [ ] Mirror updates **only** when chokepoint succeeds (`result.ok`).
- [ ] Sync remote (`*RosterSync.push` / equivalent) called from the mirror, not from each call site.
- [ ] Boundary persist preserves session's final value when still valid.
- [ ] Cycle / iteration algorithms operate on the **full** authoritative list, not a derived subset that
      excludes the current value.
- [ ] Mocktest exists that exercises both manual and auto-action paths (e.g. F key + KO promote).

## Common chokepoint locations in this repo

| Concept | Writer | Chokepoint | Mirror target |
|---------|--------|-----------|---------------|
| Active summon | `BattleSession.activeSummonEntityId` | `SummonEquipService.trySwitchActiveEntity` | `Battle.activeSummonId` + `SummonRosterSync.push` |
| Summon belt vitality | `BattleSession.summons[*].hpCurrent` | `persistSummonBeltAfterSessionEnds` (boundary only) | `Battle.summonHpCurrentByDefId` |
| Battle player HP | `session.playerHpCurrent` | `endSession` persist + `applyPlayerBattleHpToHumanoid` | `Battle.playerBattleHpCurrent` + `SummonRosterSync.push` → client `setWorldPlayerHp` (do **not** read full `Humanoid` on battle exit) |

When adding a new dual-layer concept, mirror this table row in the design doc.

## Anti-patterns

- **Mirroring at the call site.** Each new caller forgets to mirror; drift returns.
- **Resetting on exit "for safety."** Defeats the entire point of persistence; use a validity check instead.
- **Cycling the bench / "others" list.** The active item is part of the roster — cycle the full order and
  pick the next entry after the current active.
- **Two writers that occasionally copy to each other.** Pick one writer per scope; the other is a mirror.

## Workflow when this skill applies

1. Name the concept and its two layers. Write the table row (Writer / Mirror / Boundary).
2. Grep for every function that changes the writer field; list each path.
3. Identify or create one chokepoint that all paths call.
4. Move the mirror + sync push inside the chokepoint; delete duplicate mirrors at call sites.
5. Update boundary persist to honor session's final value.
6. Add a mocktest that triggers the non-obvious path (auto-action, KO, disconnect) and verify mirror updates.
