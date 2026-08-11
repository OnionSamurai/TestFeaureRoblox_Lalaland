---
title: "Asset Batch Architecture"
date: 2026-05-31
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
packages:
  - janitor
  - sift
  - promise
related:
  - "[[Feature/CoreLog/Asset-Manager-Spec]]"
  - "[[Feature/CoreLog/PlaceLimit-strategy]]"
  - "[[Tooling/package-docs/Roblox-Platform-Storage-Limits]]"
  - "[[Feature/CoreLog/Battle-Content-Suite]]"
  - "[[Feature/CoreLog/Summon-Roster-Implementation-Roadmap]]"
  - "[[Feature/CoreLog/Zone-Totem-spawn-responsibility]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
---

> [!abstract] Read first
> This doc is the **batch policy** half of runtime loading (CORE / PROFILE / EVENT-ZONE, invariants, queue rules). For **defs, triggers, AssetLoadService, tracking, and how to add assets at scale**, read **[[Feature/CoreLog/Asset-Manager-Spec]]**. PlaceLimit says *what* to store and *why*; hard platform numbers: [[Tooling/package-docs/Roblox-Platform-Storage-Limits]].

# Asset Batch Architecture

**Goal:** ship 200+ cloud assets (summons, monsters, cards, weapons, VFX) by **asset ID**, loaded in **tiered batches** so the game starts fast and never stutters when an asset is first used — and **never shows or spawns the wrong / half-loaded asset**.

**Non-goals:** this doc does not define place-size budgeting (see PlaceLimit), DataStore shape, or combat math (see [[Feature/CoreLog/Battle-Content-Suite]]).

---

## 0. Production stance (decided)

| Topic | Rule |
|-------|------|
| Heavy assets in production | **Asset ID only** (`rbxassetid://…`); loaded at runtime |
| Embedded models in `ReplicatedStorage` | **Dev / test only** (current `Assets.Summons.Base` placeholders) |
| Who owns gameplay models | **Server** loads model templates + spawns only real world clones; clients receive replicated instances |
| Who owns 2D / anim / sound | **Client** preloads light UI/presentation assets (icons, sprite sheets, animations, SFX) |
| Source of truth for what to load | **Server-owned defs** (`SummonDef`, `MonsterDef`, `ZoneDef`) + profile |

This matches the reserved `visualRigAssetId` on `SummonDef` (`src/server/Data/Battle/Summon/Registry.luau`) and the existing `spriteSheet.imageAssetId` ID pattern on `MonsterDef`.

---

## 1. Vocabulary (refined terms)

These terms are **fixed**. Use them exactly; do not introduce synonyms (no "group", "pack", "set" for batch).

| Term | Definition |
|------|------------|
| **Asset ID** | A single `rbxassetid://…` (mesh, texture, animation, sound, or model). |
| **Asset key** | A stable string we use internally to refer to one asset ID (e.g. `summon:fox:model`). Lets us swap the underlying ID without touching callers. |
| **Bundle** | All assets needed to present **one entity** (one summon / monster / weapon): model + anims + VFX + SFX + icon. A bundle splits into **required** and **optional** assets. |
| **Batch** | A **load policy tier**: a *trigger* + *priority* + *membership rule* that decides **when** a set of bundles loads. NOT a folder of IDs. |
| **Manifest** | The resolved list of asset keys a batch will load **this session** (some static, some computed). |
| **Resolver** | Code that turns game state (profile, zone) into a manifest (`BatchResolver`). |
| **Readiness gate** | A check that blocks spawn/visual until a bundle's **required** assets are `Ready`. |
| **Misload** | Any of: wrong asset shown, half-loaded asset shown, asset loaded that the player can't use yet, or a spawn that proceeds before its required bundle is `Ready`. **The architecture exists to make misload impossible.** |

### State machines (one shared definition — from PlaceLimit)

**Asset state:** `Queued → Loading → Ready` (or `→ Failed`, optional `→ Stale`).
**Slot/presenter state:** `Placeholder → Loading → Resolved` (or `→ Fallback`).

> [!important] The one rule that prevents stutter AND misload
> **A visible spawn or resolved presenter requires every asset in its bundle's `required` list to be `Ready`.** Until then it stays `Placeholder`/`Loading`. On timeout it goes `Fallback` — never raw/half-loaded, never the wrong model.

---

## 2. The three batches

```mermaid
flowchart TD
  J[Player joins] --> B0[Batch 0 — CORE]
  P[Profile + roster loaded] --> B1[Batch 1 — PROFILE]
  Z[Zone enter / totem proximity / battle predicted] --> B2[Batch 2 — EVENT/ZONE]

  B0 --> S[AssetLoadService: one queue, one cache]
  B1 --> S
  B2 --> S
  S -->|required Ready| G[Readiness gate]
  G --> SP[Server spawn / client presenter Resolved]
  S -->|timeout/fail| F[Fallback presentation]
```

### Batch 0 — CORE (default / starter)
- **Trigger:** on join, immediately (parallel with profile load, does not wait for it).
- **Membership:** a **static manifest** in shared config — assets *every* player needs regardless of ownership: global UI icons, card frame art, common battle VFX/SFX, shared rig pieces, and the **starter summon** bundle if all players get one.
- **Priority:** highest. Small and bounded. Short timeout.
- **Eviction:** never (pinned for the session).

### Batch 1 — PROFILE (ownership)
- **Trigger:** after `ProfileService` loads + roster/inventory sync fire (existing `SummonRosterSync.onProfileLoaded`, `Inventory.onProfileLoaded`).
- **Membership:** **computed** from the profile — bundles for **owned** summons, equipped weapons, active deck cards, visible inventory items.
- **Priority order inside the batch:** active summon → visible roster/inventory slots → remaining owned catalog (background). UI lists should request the light slice first (`icon` / `spriteSheet` / small SFX); full `model` loads are for world spawn, equip, summon switch, or explicit 3D preview.
- **Eviction:** background-loaded owned assets unseen for N minutes may be evicted; **active summon + visible slots are pinned.**

### Batch 2 — EVENT / ZONE (context)
- **Trigger:** zone enter (`ZoneId` attribute), totem proximity, or battle prediction. Natural source already exists: `ZoneDef.allowedMonsterIds` (`src/server/Data/Battle/Zone/Registry.luau`) and the totem/pack flow (`PackRuntime`, `Zone-Totem-spawn-responsibility`).
- **Membership:** **computed** from current `zoneId` (its monsters, zone boss, seasonal/event skins) **5–15s before** likely use.
- **Priority:** below CORE and active-PROFILE, above background-PROFILE.
- **Eviction:** drop zone-only bundles when the player leaves the zone (unless still referenced by an active battle).

> [!tip] Batches are policies, not arrays
> Do **not** hardcode three giant ID arrays. CORE is a small static manifest; PROFILE and EVENT are **resolved per session** from defs + state. This avoids duplicate IDs and stale lists.

---

## 3. Data shape (where IDs live)

Each **entity def** declares a **bundle** + **batch hints**. Defs stay **server-owned** (authority split from Battle-Content-Suite). Add fields to the existing def types rather than new parallel tables.

```lua
-- Conceptual addition to SummonDef / MonsterDef / (future) WeaponDef.
assetBundle = {
    model      = "rbxassetid://1111",            -- 3D rig (server InsertService)
    anims      = { idle = "rbxassetid://2222",   -- client Animator after preload
                   attack = "rbxassetid://3333" },
    vfx        = { spawn = "rbxassetid://4444" },
    sfx        = { hit = "rbxassetid://5555" },
    icon       = "rbxassetid://6666",            -- client ContentProvider
},

-- Which assets MUST be Ready before a visible spawn / resolved slot.
requiredForSpawn = { "model", "anims.idle" },

-- Membership hints; resolver maps these to batches. NOT a load list itself.
batchTags = { "core" }            -- or { "profile" } or { "zone:forest-zone" }
```

**Resolver builds manifests like:**

```text
coreManifest    = static config list (+ starter bundle)
profileManifest = union of bundles for owned summon/weapon/card IDs
zoneManifest    = union of bundles for ZoneDef.allowedMonsterIds (current zone)
```

**Dedupe is mandatory:** the same asset ID appearing in CORE + PROFILE loads **once**; the cache is keyed by **asset ID**, and bundles **reference** cache entries. This is a natural fit for **`sift`** set ops on ID lists (see [[Tooling/package-docs/PACKAGES_OVERVIEW]]).

---

## 4. Who loads what (Roblox APIs)

| Asset type | Loader | API | Notes |
|------------|--------|-----|-------|
| 3D model / rig | **Server** | `InsertService:LoadAsset(id)` → cache template off-world → clone to `Workspace` when gated | Reserved via `visualRigAssetId`. Wrap in **`promise`**; never block the main thread. |
| Texture / sprite sheet / UI icon | **Client** | `ContentProvider:PreloadAsync({...})` | Same pattern monsters already use (`spriteSheet.imageAssetId`). |
| Animation | **Client** (server too if server-driven) | preload then `Animator:LoadAnimation` | Preload before first play to avoid first-use hitch. |
| Sound | **Client** | `ContentProvider:PreloadAsync` | |

> [!warning] Do not put production gameplay models in `ReplicatedStorage`
> Everything in RS replicates to every client at join. For 200+ entities this is the mobile-crash path PlaceLimit warns about. Server loads model templates on demand, keeps cold templates off-world, and replicates only **spawned world clones** (for example the current companion, equipped weapon, or alive zone monsters) — not the whole owned roster or full catalog.

---

## 5. Loading engine (`AssetLoadService`)

**One** service, **one** queue, **one** cache — the three batches feed the same engine with different priority. Two separate loaders fighting each other is an anti-pattern.

Responsibilities (from PlaceLimit §"Suggested implementation boundaries"):
- Register/request by **asset key**; return current state; let callers **subscribe** to transitions.
- **Priority queue** across batches:
  1. visible UI slots (current viewport)
  2. active summon / near-viewport
  3. predicted zone/encounter
  4. background catalog completion
- **Concurrency cap:** 4–8 active loads.
- **Chunking:** 10–20 IDs per slice; yield between slices (`task.wait()`) to avoid frame spikes — mirrors the staggering note in `Startup-Single-Entry-Point`.
- **Retry:** bounded exponential backoff on `Failed`.
- **Timeout:** deterministic per **required** bundle; on timeout → `Fallback`, keep retrying in background.
- **Cache + eviction:** keyed by asset ID; LRU eviction of low-priority/`Stale` entries; **pin** CORE + active.
- **Cleanup:** every connection / `InsertService` result / preload thread tracked with **`janitor`** (see [[Tooling/package-docs/PACKAGES_OVERVIEW]] and the project Janitor rule); link per-player loaders to the player so leaving cleans up zone batches.

---

## 6. Anti-misload guarantees (the part you care about)

Misload is prevented by **invariants**, not by hoping the order is right.

> [!important] Invariants — must always hold
> 1. **Key indirection:** callers reference **asset keys**, never raw IDs. Swapping an ID can never point a caller at the wrong asset because the key resolves through the def.
> 2. **Bundle atomicity:** a spawn reads readiness for the **whole required list**, not a single asset. Partial readiness = still `Loading`.
> 3. **Gate before reveal:** `Resolved`/visible-spawn is reachable **only** through the readiness gate. There is no code path that parents a mesh or shows a slot without passing the gate.
> 4. **Ownership/zone scoping:** PROFILE assets load only for owned IDs; ZONE assets load only for the current zone. A player can never trigger another player's profile batch or an unrelated zone's batch.
> 5. **Single resolution per asset ID:** the cache guarantees one load per ID; concurrent requests share the same in-flight promise (no double-load, no race to two different instances).
> 6. **Fallback ≠ wrong asset:** on timeout/fail the presenter shows an **intentional** placeholder/fallback (generic orb / default icon), explicitly distinct from any real entity, so a fallback is never mistaken for a specific summon.
> 7. **Version safety (optional `Stale`):** if a def's ID changes mid-session, the old cached instance is marked `Stale` and re-resolved before reuse.

**Validation hook:** extend the existing `ValidateCatalogs` pass (`src/server/Data/Battle/ValidateCatalogs.luau`) to assert, at startup:
- every `requiredForSpawn` key exists in that def's `assetBundle`;
- every `batchTags` zone tag (`zone:<id>`) matches a real `ZoneDef.zoneId`;
- no entity referenced by a `ZoneDef.allowedMonsterIds` is missing a bundle.

This catches misload causes **before** runtime — the same way zone/monster cross-refs are validated today.

---

## 7. Failure & UX policy (no stutter)

- Render **all** UI slots immediately as `Placeholder`; never block a whole panel for one asset.
- Gate **only** visible gameplay spawn on the required bundle.
- On `Failed`/timeout: `Fallback`, continue background retry; never hard-lock battle or hand flow.
- Emit telemetry/log markers per batch (`Failed` count, timeout frequency) via central `DebugLog` to tune priorities.

**Team rule (from PlaceLimit, restated):** no asset-dependent object ever appears half-loaded. It is exactly one of: intentional **Placeholder**, fully **Ready**, or intentional **Fallback**.

---

## 8. Mapping to current code (have vs build)

| Have today | Build for batches |
|------------|-------------------|
| `SummonDef.visualRigAssetId` (reserved) | `assetBundle` + `requiredForSpawn` + `batchTags` on defs |
| `MonsterDef.spriteSheet.imageAssetId` (ID pattern) | Same bundle shape for summons / weapons |
| `ZoneDef.allowedMonsterIds` | EVENT/ZONE resolver + proximity preload trigger |
| `ProfileService` + `SummonRosterSync.onProfileLoaded` | PROFILE resolver (owned → manifest) |
| `SummonWorldVisuals` / `SummonVisualSmoother` (RS clone, dev path) | Production path: server `InsertService` load → replicate; client preload icons/anims |
| `ValidateCatalogs` | Add bundle/zone-tag/required-key assertions |
| `PackRuntime` staggered spawn | Gate pack spawn on zone bundle readiness |

---

## 9. Build order (incremental, low risk)

1. **Schema:** add `assetBundle`, `requiredForSpawn`, `batchTags` to defs (start with summons). Keep RS placeholders as fallback while empty.
2. **Validation:** extend `ValidateCatalogs` with the §6 assertions.
3. **Engine:** `AssetLoadService` (queue + cache + state + janitor) — client first (icons/anims), then server `InsertService` loader.
4. **CORE batch:** static manifest + starter bundle on join.
5. **PROFILE batch:** resolver off `SummonRosterSync` / inventory.
6. **EVENT/ZONE batch:** resolver off `ZoneDef` + totem proximity preload.
7. **Gate swap:** route `SummonWorldVisuals` / pack spawn through the readiness gate; retire RS-clone path for production assets.

> [!note] Skill
> The repeatable decision procedure for *assigning an asset to a batch without misload* lives in the project skill **`asset-batch-assignment`** (`.cursor/skills/features/asset-batch-assignment/SKILL.md`). Use it whenever adding or moving an asset.

---

## Changelog

| Date | Change |
|------|--------|
| 2026-05-31 | Initial spec: three-batch model (CORE / PROFILE / EVENT-ZONE), bundle schema, `AssetLoadService`, anti-misload invariants, validation hooks, build order. Companion skill `asset-batch-assignment` added. |
