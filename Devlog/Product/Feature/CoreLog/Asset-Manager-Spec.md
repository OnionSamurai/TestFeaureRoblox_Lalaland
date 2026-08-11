---
title: "Asset Manager — implementation & author spec"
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
  - "[[Feature/CoreLog/Asset-Batch-Architecture]]"
  - "[[Feature/CoreLog/PlaceLimit-strategy]]"
  - "[[Feature/CoreLog/Battle-Content-Suite]]"
  - "[[Feature/CoreLog/Zone-Totem-spawn-responsibility]]"
  - "[[Feature/CoreLog/Summon-Roster-Implementation-Roadmap]]"
  - "[[Tooling/package-docs/Roblox-Platform-Storage-Limits]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
---

> [!abstract] How this doc relates to others
> - **Start here → §1 Authoring** — upload asset ID → paste on def; no manual batch lists.
> - **[[Feature/CoreLog/Asset-Batch-Architecture]]** — batch *policies* (CORE / PROFILE / EVENT-ZONE), anti-misload invariants, queue rules.
> - **[[Feature/CoreLog/PlaceLimit-strategy]]** — place size vs runtime memory; hybrid UX (placeholder / fallback).
> - **Skill:** `.cursor/skills/features/asset-batch-assignment/SKILL.md` — short checklist when adding one asset.

# Asset Manager — implementation & author spec

**Asset Manager** = entity **defs** (catalog) + **BatchResolver** (when/what list) + **AssetLoadService** (download, cache, Ready). Batch policies: [[Feature/CoreLog/Asset-Batch-Architecture]].

---

## 1. Authoring: assign per entity, not per batch list

You **never** maintain three master files sorting 200 summons + 100 cards + 20 globals.

**Workflow:** publish on Roblox → copy `rbxassetid` → paste into the **entity def** → optional `batchTags` → boot validation catches mistakes.

### Step A — One def per entity

Each summon gets **one** `summon_<id>.luau`. Put IDs there:

```lua
-- src/server/Data/Battle/Summon/summon_starter_fox.luau
return {
    id = "summon_starter_fox",
    label = "Starter Fox",
    -- existing gameplay fields ...

    assetBundle = {
        model = "rbxassetid://UPLOADED_MODEL_ID",
        anims = {
            idle = "rbxassetid://ANIM_IDLE",
            attack = "rbxassetid://ANIM_ATTACK",
        },
        icon = "rbxassetid://ICON",
        vfx = { spawn = "rbxassetid://VFX_SPAWN" },
    },

    requiredForSpawn = { "model", "anims.idle" },

    batchTags = { "core" }, -- ONLY if every player gets this at join
}
```

```lua
-- Owned / gacha summon — usually NO batchTags
return {
    id = "summon_legend_dragon",
    assetBundle = { model = "rbxassetid://…", anims = { idle = "rbxassetid://…" }, icon = "rbxassetid://…" },
    requiredForSpawn = { "model", "anims.idle" },
    -- PROFILE batch picks this up from roster ownership automatically
}
```

```lua
-- Zone monster
return {
    id = "monster_forest_wolf",
    spriteSheet = { imageAssetId = "rbxassetid://…", ... }, -- existing pattern
    assetBundle = { icon = "rbxassetid://…" },
    batchTags = { "zone:forest-zone" },
}
```

### Step B — When to use `batchTags`

| Tag | Put on def when |
|-----|-----------------|
| `"core"` | Every player needs it at join (starter summon, shared rig ref) |
| `"profile"` | Optional; usually **omit** — ownership drives PROFILE |
| `"zone:<zoneId>"` | Content only used in that zone (`<zoneId>` must match `ZoneDef.zoneId`) |

### Step C — CORE manifest (small, hand-written once)

Globals that are **not** tied to one entity live here (~20 lines, not 200 summons):

```lua
-- src/shared/config/AssetBatchCoreManifest.luau (conceptual)
return {
    globalAssetKeys = {
        "ui:card_frame",
        "ui:hand_backing",
        "vfx:hit_common",
    },
    alwaysOwnedEntities = {
        { kind = "Summon", id = "summon_starter_fox" },
    },
}
```

### Step D — Validate at boot

Extend `ValidateCatalogs.luau` so misassignment fails in Studio, not on a player's phone:

- Every `requiredForSpawn` path exists in `assetBundle`
- Every `batchTags` `zone:*` matches a real `ZoneDef`
- Every `ZoneDef.allowedMonsterIds` entry has an `assetBundle`
- No duplicate/conflicting required keys

> [!tip] Def = **what** to load; triggers + manager = **when**
> Pasting IDs on the def fixes **assignment**. Downloads still go through `AssetLoadService` once built (§7–§8).

---

## 2. Mental model

```text
Def           = recipe card     (this summon needs rbxassetid X, Y, Z)
Game event    = kitchen bell    (player joined / profile ready / entered zone)
BatchResolver = order slip      (list of recipes to cook this moment)
AssetLoadService = kitchen       (actually downloads, tracks Ready, dedupes)
Consumer      = waiter           (spawn/UI asks: "is fox bundle Ready?" — never loads alone)
```

### Load / cache / spawn / show (keep these separate)

Most confusion comes from using "load" and "spawn" as the same word. They are different steps:

| Term | Meaning | Where |
|------|---------|-------|
| **Preload UI asset** | Client downloads light content so a list can draw quickly: `icon`, `spriteSheet`, small UI SFX. | Client |
| **Load model template** | Server calls `InsertService:LoadAsset(assetId)` and keeps a reusable template/cache entry off-world. | Server cache / `ServerStorage`-like storage |
| **Spawn world instance** | Server clones a ready template and parents the clone into `Workspace` because it should exist in the world. | Server → `Workspace` |
| **Replicate world instance** | Clients in the same server receive the spawned instance / replicated driver part and can render it. | Server → clients |
| **Show UI presenter** | A roster/card/inventory row changes from placeholder to icon/resolved visual once its light assets are ready. | Client UI |

**UI lists do not need the whole 3D bundle.** Roster, inventory, and card lists should usually request only `icon` / `spriteSheet` / small SFX first. The `model` and heavy rig assets stay deferred until world spawn, equip, summon switch, or an explicit 3D preview needs them.

**"Active" also has two meanings:**

| Phrase | Means |
|--------|-------|
| **Active summon** | The player's currently selected / following / battle-leading summon. This gets highest PROFILE priority and stays pinned. |
| **Active world clone** | A real spawned instance in `Workspace` (for example a companion currently out, a zone monster, an equipped weapon). This is what replicates to other clients. |

PROFILE can still background-load the player's **owned** bundles after profile sync. That does **not** mean every owned model is spawned in `Workspace`; it only means the bundle can become ready in cache. World replication stays limited to the clones that actually exist in the world.

### What a def is — and is not

A `SummonDef` / `MonsterDef` / `CardDef` module under `src/server/Data/Battle/` is a **server-owned catalog entry**.

| Def **does** | Def **does not** |
|--------------|------------------|
| Store gameplay data (`combatHpMax`, loot, etc.) | Run `InsertService` or `PreloadAsync` by itself |
| Store **`assetBundle`** (rbxasset IDs for this entity) | Decide **when** to load (triggers + resolver) |
| Store **`requiredForSpawn`** (minimum Ready set) | Live in `ReplicatedStorage` as a heavy model (dev/test only) |
| Optionally store **`batchTags`** (CORE / zone hints) | Replace profile ownership for PROFILE batch |

---

## 3. System diagram (center logic + triggers)

```mermaid
sequenceDiagram
  participant GE as Game event
  participant BR as BatchResolver
  participant ALS as AssetLoadService
  participant Cache as Cache per asset ID
  participant C as Consumer spawn/UI

  GE->>BR: join / profile / zone enter
  BR->>BR: read defs + profile + ZoneDef
  BR->>ALS: enqueue manifest priority
  ALS->>Cache: Queued → Loading → Ready
  C->>ALS: isBundleReady entityId
  ALS-->>C: Ready / Loading / Failed
  alt all required Ready
    C->>C: spawn or Resolved presenter
  else timeout
    C->>C: Fallback placeholder
  end
```

### Trigger table (what fires loading)

| Batch tier | Game event (trigger) | Resolver input | Existing hook in repo |
|------------|----------------------|----------------|------------------------|
| **CORE** | Player joins | `AssetBatchCoreManifest` + defs tagged `"core"` | Client/server bootstrap (to wire) |
| **PROFILE** | Profile + roster/inventory ready | Owned summon/card/weapon IDs from profile | `ProfileService` → `SummonRosterSync.onProfileLoaded`, `Inventory.onProfileLoaded` |
| **EVENT/ZONE** | Zone enter, totem proximity, battle predicted | `ZoneDef.allowedMonsterIds` + defs tagged `zone:<id>` | `TotemRegistry`, `PackRuntime`, `ZoneDef` (`src/server/Data/Battle/Zone/`) |

**Center logic = `AssetLoadService`.** Nothing else should own a second download queue.

---

## 4. Where things sit in the project (not in Studio folders)

Batches are **not** packages, not `ReplicatedStorage` model trees, not Wally packages.

```text
src/server/Data/Battle/
  Summon/summon_*.luau          ← assetBundle + gameplay (author here — §1)
  Monster/monster_*.luau
  Card/card_*.luau              ← usually light (icon + optional VFX)
  Zone/zone_*.luau              ← allowedMonsterIds → zone batch source
  ValidateCatalogs.luau         ← boot-time bundle/tag checks (§1 Step D)

src/shared/config/
  AssetBatchCoreManifest.luau   ← ONLY hand-curated global list (§1 Step C)

src/server/Assets/              ← build (not in repo yet)
  BatchResolver.luau
  AssetLoadService.luau

src/client/Assets/              ← build (not in repo yet)
  AssetLoadService.luau         ← ContentProvider for 2D/anim/sound
```

| Storage | Production rule |
|---------|-----------------|
| **Def modules** | Asset IDs + bundle shape |
| **RS `Assets.Summons.Base`** | Dev/test placeholders only (`SummonVisualSmoother` clone path) |
| **ServerStorage / RS model dumps** | Not used for 200+ production entities |
| **Cloud** | Meshes/models via published asset ID; loaded at runtime |

---

## 5. How batches become lists (resolver, not manual sort)

### PROFILE (200 summons — load only what player owns)

```text
profile.ownedSummonIds = { "summon_starter_fox", "summon_ice_sprite", ... }  -- e.g. 15 IDs

profileManifest = ⋃ bundle(SummonDefs.get(id)) for id in ownedSummonIds
```

Player with 15 summons → ~15 bundles → deduped asset IDs in queue — **not 200**.

Priority inside PROFILE:

1. Active summon bundle  
2. Visible roster / inventory slots  
3. Rest of owned catalog (background, evictable)

### EVENT/ZONE (monsters in current zone only)

```text
zone = ZoneDefs.getByZoneId("forest-zone")
zoneManifest = ⋃ bundle(MonsterDefs.get(id)) for id in zone.allowedMonsterIds
```

Entering forest might load **2–5** monster bundles, not the full bestiary.

### CORE (globals + starters)

```text
coreManifest = globalAssetKeys + bundles(alwaysOwnedEntities)
```

Typically **~20–50** asset keys total.

### Scale example

| Catalog size | Stored as | Loaded at join | After profile | In one zone |
|--------------|-----------|----------------|---------------|-------------|
| 20 globals | Core manifest | ~20 | — | — |
| 100 cards | 100 def files | 0 | owned only (~30 icons) | 0 |
| 200 summons | 200 def files | 1 starter | owned only (~15 bundles) | 0 |
| 50 monsters | 50 defs + zones | 0 | 0 | ~2–5 bundles |

---

## 6. Bundle weight by entity type (avoid treating cards like summons)

| Kind | Typical `assetBundle` | Loader | Blocks spawn? |
|------|----------------------|--------|---------------|
| **Card** | `icon`, optional `vfx:play` | Client preload | Usually icon only for hand UI |
| **Summon** | `model`, `anims`, `icon`, spawn `vfx` | Server model + client anims | Yes — `requiredForSpawn` on world spawn |
| **Monster (2D)** | `spriteSheet` / `icon` | Client (existing `MonsterAnimationService` path) | Zone encounter / battle sprite |
| **Monster (3D)** | `model` + anims | Server + client | Pack spawn gate |
| **Weapon** | `model`, grip offsets, anims | Server equip + client preload | When equipped |

100 cards ≠ 100 full 3D rigs. Most cards are **light icon bundles**.

---

## 7. AssetLoadService — tracking & API (implementation target)

### Per-asset cache (dedupe center)

```lua
-- Conceptual shape (server and/or client)
type AssetEntry = {
    assetId: string,
    state: "Queued" | "Loading" | "Ready" | "Failed" | "Stale",
    promise: any?,       -- shared in-flight load
    instance: Instance?, -- server: cloned template; client: preloaded content id
    lastError: string?,
    pinCount: number?,   -- CORE + active summon pinned
}

cache: { [string]: AssetEntry }  -- key = rbxassetid string
```

**Rules:**

- First request for an ID starts load; concurrent requests **await the same promise**.
- Same ID in CORE + PROFILE → **one** cache row.
- Evict only non-pinned, low-priority entries (zone left, background PROFILE).

### Per-entity bundle readiness

```lua
function isBundleReady(entityKind: string, entityId: string): boolean
    local def = CatalogIndex.get(entityKind, entityId)
    for _, path in def.requiredForSpawn do
        local assetId = resolvePath(def.assetBundle, path)
        if cache[assetId].state ~= "Ready" then
            return false
        end
    end
    return true
end
```

Consumers (**`SummonWorldVisuals`**, roster UI, **`PackRuntime`**) call this — they do **not** call `InsertService` directly.

### Suggested public API

| Method | Purpose |
|--------|---------|
| `enqueue(manifest, priority)` | BatchResolver output → queue |
| `getState(assetId)` | `Queued` / `Loading` / `Ready` / `Failed` |
| `whenReady(assetId, callback)` | Subscribe (or Promise) |
| `isBundleReady(kind, id)` | Gate spawn/UI |
| `pin(assetId)` / `unpin(assetId)` | Active summon / CORE |
| `evictZone(zoneId)` | Player left zone |

Wrap loads in **`promise`**; track connections/instances with **`janitor`** (per player or per session).

### Who calls which Roblox API

| Asset | Side | API |
|-------|------|-----|
| 3D model | Server | `InsertService:LoadAsset` → cache template off-world → clone → parent `Workspace` when gated |
| Texture, sprite, icon | Client | `ContentProvider:PreloadAsync` for UI lists / sprites |
| Animation | Client | Preload then `Animator:LoadAnimation` |
| Sound | Client | `ContentProvider:PreloadAsync` |

---

## 8. Consumer contract (spawn / UI)

Every visual path must be one of:

| Presenter state | When |
|-----------------|------|
| **Placeholder** | Immediately; bundle not Ready |
| **Resolved** | All `requiredForSpawn` Ready |
| **Fallback** | Timeout or Failed (intentional generic orb/icon — never wrong entity) |

**Forbidden:** parenting a half-loaded mesh, showing a specific summon icon before its bundle is Ready, loading another player's PROFILE assets.

**UI contract:** a list row may resolve using only the light UI slice of a bundle (`icon`, `spriteSheet`, small UI SFX). It should not download the full `model` just because the row is visible. Use placeholders for icons that are not ready yet; load heavier models only for world spawn/equip/summon switch or a deliberate 3D preview.

**World spawn contract:** `spawn` means the server creates a real world instance. The server may first load/cache a hidden template, but the visible clone only becomes a Workspace instance after required assets pass the gate. Do not keep every owned rig hidden in `Workspace`; keep cold templates off-world and evict low-priority cache entries when needed.

**Witness contract:** another player's active world clone / server driver can replicate to clients even if the witness does not own that summon. The witness does not get that summon in their PROFILE preload; they only receive/render what exists in the shared world.

Current dev path (`ReplicatedStorage.Assets.Summons.Base` + `SummonVisualSmoother`) remains until production IDs + gate are wired; then switch attribute `SummonVisualAsset` to drive **server-loaded** template or replicated instance.

---

## 9. Shared rigs & variant IDs (optional dedupe at authoring)

Many summons can share one rig asset ID:

```lua
assetBundle = {
    model = "rbxassetid://SHARED_RIG_01",
    skin = "rbxassetid://FOX_MATERIAL_VARIANT",
    anims = { idle = "rbxassetid://…" },
}
```

Cache loads `SHARED_RIG_01` once; 50 variants reuse it.

---

## 10. What putting IDs on defs solves vs what code must still build

| Putting `rbxassetid` on def solves | Still requires implementation |
|-----------------------------------|------------------------------|
| Catalog: which entity uses which cloud asset | `AssetLoadService` queue + cache |
| No 200 models in RS | Triggers wired to resolver |
| PROFILE = owned-only loading | Readiness gates on spawn/UI |
| ZONE = current zone monsters only | `InsertService` server path for summons |
| Boot validation of bad IDs/tags | Retire RS-clone path for production |
| Clear author workflow (upload → paste) | Telemetry / DebugLog for Failed/timeout |

**Your understanding is correct:** defs hold bundle IDs; batches are mostly **computed** from profile + zone. IDs on defs alone do not download anything until the manager exists.

---

## 11. FAQ (from design discussions)

### Are batches sorted packages in Studio?
**No.** They are load policies in Luau. Asset IDs live on **defs**; manifests are computed at runtime.

### Does ReplicatedStorage auto-convert my model to an asset ID?
**No.** You publish/upload, get an ID, paste into `assetBundle`. The place instance tree is separate from cloud storage.

### If I batch, what triggers the load?
**Game events** (join, profile loaded, zone enter) → **BatchResolver** → **AssetLoadService.enqueue**.

### How do we track?
**Per asset ID** in a cache (`state`). **Per entity** via `isBundleReady` over `requiredForSpawn`.

### 200 summons — won't it be a mess?
**200 def files**, yes; **200 manual batch assignments**, no. PROFILE loads **owned** count only; CORE manifest stays small; ZONE loads **current zone** monsters only.

### Is the def a script that tells server what and when to load?
**Half right:** def = **what** (+ optional `batchTags`). **When** = triggers elsewhere that read defs.

---

## 12. Build order (author-first)

1. **§1** — Add `assetBundle` / `requiredForSpawn` / `batchTags` to summon defs (paste uploaded IDs).  
2. **§1 Step D** — Extend `ValidateCatalogs`.  
3. **§1 Step C** — Add `AssetBatchCoreManifest.luau`.  
4. Client `AssetLoadService` — icons/sprites first.  
5. Server `AssetLoadService` — `InsertService` for summons.  
6. `BatchResolver` + wire profile/zone triggers.  
7. Readiness gates in `SummonWorldVisuals` / pack spawn; keep RS path as dev fallback.

---

## 13. Doc map (avoid duplication)

| Question | Read |
|----------|------|
| How do I add an asset ID to the project? | **§1 this doc** |
| What are CORE / PROFILE / ZONE rules? | [[Feature/CoreLog/Asset-Batch-Architecture]] |
| How do I add one asset without misload? | Skill `asset-batch-assignment` |
| Manager internals, triggers, scale? | §2–§7 this doc |
| Place file 100MB vs RAM? | [[Tooling/package-docs/Roblox-Platform-Storage-Limits]], [[Feature/CoreLog/PlaceLimit-strategy]] |
| Server authority for defs? | [[Feature/CoreLog/Battle-Content-Suite]] |

---

## Changelog

| Date | Change |
|------|--------|
| 2026-05-31 | Initial Asset Manager spec. |
| 2026-05-31 | Reordered: **§1 Authoring** moved to top (Steps A–D first); renumbered remaining sections; abstract points to §1. |
