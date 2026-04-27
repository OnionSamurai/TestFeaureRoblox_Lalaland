# Mocktest inventory

Reference list of **mocktest inputs**, **temporary mocktest scripts**, **environment policy**, and **supporting code paths** so we can find them later. Last updated: **2026-04-18** (ally-tag mocktest isolated; production **battle summon** unit is separate — see [Card-Summon-Battle-Core.md §2.6](Card-Summon-Battle-Core.md)).

To refresh: search the repo for `mocktest`, `Mocktest`, `BattleRadiusSpawnMocktest`, `battleradius`, `AllyTaggedWorldTargetMocktest`.

---

## Environment policy (`MocktestPolicy`)

| Item | Path |
|------|------|
| Shared gate | `src/shared/config/MocktestPolicy.luau` |

**Rules**

- **`ALLOWED_PLACE_IDS`**: Roblox place ids where mocktest is **on** for published sessions. Current dev place: **`74451223904199`**.
- **`ALLOW_IN_STUDIO`**: When `true`, `RunService:IsStudio()` also enables mocktest (local iteration without depending on place id). Set to **`false`** if you must disable mocktest even in Studio (e.g. when auditing a production place file locally).

**Wired callers**

- `src/server_mocktest/BattleRadiusSpawnMocktest.luau` — ignores `BattleRadiusSpawnMocktest` remote when disabled (only synced in dev Rojo profile).
- `src/client_mocktest/BattleRadiusSpawnMocktest.client.luau` — script exits immediately when disabled (no `G` listener).
- `src/client_mocktest/AllyTaggedWorldTargetMocktestClient.luau` — no tagged-`ally` pick when disabled.
- `src/server_mocktest/AllyTaggedWorldTargetMocktestServer.luau` — no self-proxy world ally resolve when disabled.

**Production live place**

- Do **not** add the live player-facing place id to `ALLOWED_PLACE_IDS`.
- If live and dev share one place id, mocktest cannot be separated by place id alone; use a separate staging place or set `ALLOW_IN_STUDIO = false` and rely on other controls.

---

## Rojo: dev vs prod trees

| File | Role |
|------|------|
| `default.project.json` | **Dev / default sync**: maps `ServerScriptService.Mocktest` → `src/server_mocktest`, `StarterPlayerScripts.Mocktest` → `src/client_mocktest`. |
| `production.project.json` | **Prod sync**: same tree as default **except** no `Mocktest` folders — **all** `src/*_mocktest` scripts are omitted from the place. |

**Commands**

- Dev: `rojo serve` (uses `default.project.json`) or `rojo serve default.project.json`
- Prod build: `rojo serve production.project.json` / `rojo build production.project.json -o Place.rbxlx` (adjust flags to your pipeline)

**Folders (`*_mocktest`)**

- `src/client_mocktest/` — client-only mocktest scripts (battle-radius spawn input, ally-tag resolver, …).
- `src/server_mocktest/` — server-only mocktest (`MocktestEntry.server.luau` starts what must run at boot; other modules may be loaded lazily).

**Production main tree (no mocktest payload fields)**

- Shared targeting (`ClientTargetSystem`, `TargetPayloadSchema`, `TargetResolver`) handles **real** ally/enemy/self/free only.
- `HandApp` uses `OptionalMocktestClientHooks` to call into `StarterPlayerScripts.Mocktest` **if that folder exists** (default Rojo only).
- `BattleSession` uses `OptionalMocktestTargetHook` to call into `ServerScriptService.Mocktest` **if that folder exists**. In prod Rojo profiles without Mocktest, those hooks are no-ops and the ally-tag path **cannot** run.

**Remote**

- `src/server/Remotes/init.luau` still ensures `BattleRadiusSpawnMocktest`, `BattleradiusProximityRaceResult`, and `BattleradiusProximityWinnerBattle` for both profiles (harmless in prod if unused). Remove from `Remotes` later if you want zero prod surface.

---

## Standalone temporary scripts

| Item | Path | Behavior |
|------|------|----------|
| Client input | `src/client_mocktest/BattleRadiusSpawnMocktest.client.luau` | **Key `G`** (skipped if `gameProcessedEvent`) fires `ReplicatedStorage.BattleRadiusSpawnMocktest`. Cooldown **0.35s**. Janitor on `InputBegan`. |
| Server utility | `src/server_mocktest/BattleRadiusSpawnMocktest.luau` | On `BattleRadiusSpawnMocktest`: clears that player’s prior markers; spawns **6** neon cylinders in a **radius 14** ring at HRP; parent `Workspace.MocktestBattleRadiusMarkers`; **CollectionService** tag **`battleradius`**; attributes `ZoneId` (`zone_forest_1`), `MocktestBattleRadius`, `MocktestOwnerUserId`. Cleanup on `PlayerRemoving`. |

### Wiring (battle-radius mocktest)

- `src/server/Remotes/init.luau` — `ensureRemote("BattleRadiusSpawnMocktest", "RemoteEvent")`
- `src/server_mocktest/MocktestEntry.server.luau` — `require` + `BattleRadiusSpawnMocktest.start()` (+ proximity mocktest) (dev Rojo only)

---

## Ally world-tag mocktest (isolated modules)

Use CollectionService tag **`ally`** (singular) on a world model/part. Dev profile only.

| Piece | Path | Role |
|-------|------|------|
| Client pick | `src/client_mocktest/AllyTaggedWorldTargetMocktestClient.luau` | After normal `ClientTargetSystem.resolveAllyTargetUnderMouse` misses: ray + tagged `ally` → payload shape `allyUserId = local player`, `allyIsHumanoid = false`, `allyWorldCenter` set. Gated by `MocktestPolicy`. |
| Client bridge | `src/client/ui/CardHand/OptionalMocktestClientHooks.luau` | `require` of `StarterPlayerScripts.Mocktest.AllyTaggedWorldTargetMocktestClient` when folder exists. |
| Server resolve | `src/server_mocktest/AllyTaggedWorldTargetMocktestServer.luau` | After main `TargetResolver.resolve` fails: accepts the self + non-humanoid + `allyWorldCenter` contract; gated by `MocktestPolicy`. |
| Server bridge | `src/server/Battle/Targeting/OptionalMocktestTargetHook.luau` | `require` of `ServerScriptService.Mocktest.AllyTaggedWorldTargetMocktestServer` when folder exists. |
| Session | `src/server/Battle/BattleSession.luau` | Calls optional hook only after main resolver returns nil. |
| VFX | `src/client/ui/CardHand/BattleSkillVfxClient.luau` | Uses `resolvedAllyWorldCenter` when `resolvedAllyIsHumanoid == false` (works for any server-valid world anchor). |

**Wire format:** there is **no** `mocktestAlliesTagHit` (or other mocktest-only) field on `BattlePlayCard` payloads — only normal ally fields with a tight server-side contract inside `server_mocktest`.

### Doc vs code (tag name)

- Older devlog prose may say **`allies`**; **runtime** uses tag **`ally`** in `AllyTaggedWorldTargetMocktestClient.luau`.

---

## Cursor workflow (not Roblox)

- `.cursor/rules/mocktest-temporary-workflow.mdc` — when the user says **mocktest**, treat as temporary prototype first; promote to production only on explicit request.

---

## Quick grep checklist

```text
mocktest
Mocktest
BattleRadiusSpawnMocktest
AllyTaggedWorldTargetMocktest
OptionalMocktestTargetHook
OptionalMocktestClientHooks
```
