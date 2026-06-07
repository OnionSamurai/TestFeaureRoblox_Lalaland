---
name: asset-batch-assignment
description: >-
  [Roblox][Assets] Assigns a production asset (summon, monster, weapon, card, VFX) to the correct load
  batch (CORE / PROFILE / EVENT-ZONE) and bundle, following Devlog/Feature/CoreLog/Asset-Manager-Spec.md and Asset-Batch-Architecture.md,
  so the game loads smoothly with zero misload. Use when adding/moving an asset ID, editing a def's
  assetBundle/requiredForSpawn/batchTags, wiring AssetLoadService, or when the user mentions asset batches,
  preload tiers, InsertService loading, place limit runtime loading, or stutter-free asset loading.
  NOT for place-file size budgeting (use PlaceLimit-strategy) or combat math (use Battle-Content-Suite).
disable-model-invocation: true
---

# Asset Batch Assignment

Repeatable procedure to put a production asset in the right batch + bundle with **no misload**.

- **Author workflow & manager:** [`Devlog/Feature/CoreLog/Asset-Manager-Spec.md`](../../../Devlog/Feature/CoreLog/Asset-Manager-Spec.md)
- **Batch policies:** [`Devlog/Feature/CoreLog/Asset-Batch-Architecture.md`](../../../Devlog/Feature/CoreLog/Asset-Batch-Architecture.md)

This skill is the short checklist; read the specs for rationale.

## Fixed terms (do not invent synonyms)

- **Asset ID** — one `rbxassetid://…`.
- **Asset key** — stable internal string (e.g. `summon:fox:model`); callers use keys, never raw IDs.
- **Bundle** — everything to present ONE entity: `model`, `anims`, `vfx`, `sfx`, `icon`, split into **required** vs optional.
- **Batch** — a load *policy tier* (trigger + priority + membership), NOT a folder/array of IDs.
- **Misload** — wrong asset, half-loaded asset, asset loaded the player can't use, or spawn before required bundle is `Ready`.

## Step 1 — Decide the batch (trigger answers this)

Pick by **when the asset can first be needed**, not by what it is:

| Question | If yes → batch |
|----------|----------------|
| Does EVERY player need it regardless of ownership/zone (global UI, common VFX/SFX, shared rig, starter)? | **CORE** |
| Is it tied to what THIS player owns/equips (owned summon, equipped weapon, deck card, inventory item)? | **PROFILE** |
| Is it tied to a place/context (zone monster, zone boss, event/seasonal skin)? | **EVENT/ZONE** |

Tie-break: if it fits more than one, pick the **earliest** trigger (CORE > PROFILE > EVENT/ZONE) only if it is truly always-needed; otherwise prefer the **narrower** scope to avoid loading assets a player can't use.

## Step 2 — Set `batchTags` (membership hint, not a load list)

```lua
batchTags = { "core" }            -- CORE: static manifest membership
batchTags = { "profile" }         -- PROFILE: resolved from ownership
batchTags = { "zone:forest-zone" } -- EVENT/ZONE: must match a real ZoneDef.zoneId
```

Zone tags MUST be `zone:<zoneId>` where `<zoneId>` exists in `src/server/Data/Battle/Zone/Registry.luau`.

## Step 3 — Define the bundle + required list

Add `assetBundle` to the server-owned def (`SummonDef`, `MonsterDef`, future `WeaponDef`). Keep defs server-side (authority split).

```lua
assetBundle = {
    model = "rbxassetid://…",
    anims = { idle = "rbxassetid://…", attack = "rbxassetid://…" },
    vfx   = { spawn = "rbxassetid://…" },
    sfx   = { hit = "rbxassetid://…" },
    icon  = "rbxassetid://…",
},
requiredForSpawn = { "model", "anims.idle" }, -- minimum to show without misload
```

Rule: `requiredForSpawn` = only what is needed for a believable first appearance. Cosmetic/secondary assets stay optional (load in background).

## Step 4 — Confirm the loader per asset type

| Asset type | Loader | API |
|------------|--------|-----|
| 3D model / rig | **Server** | `InsertService:LoadAsset` → clone to Workspace (wrap in `promise`, track in `janitor`) |
| Texture / sprite / icon | **Client** | `ContentProvider:PreloadAsync` |
| Animation | **Client** (server if server-driven) | preload → `Animator:LoadAnimation` |
| Sound | **Client** | `ContentProvider:PreloadAsync` |

Never park production gameplay models in `ReplicatedStorage` (RS = dev/test placeholders only).

## Step 5 — Anti-misload checklist (all must pass)

Copy and verify before finishing:

```
- [ ] Caller uses an ASSET KEY, never a raw rbxassetid
- [ ] requiredForSpawn lists ONLY assets present in this assetBundle
- [ ] Spawn/presenter reaches Resolved ONLY through the readiness gate
- [ ] PROFILE asset loads only for owned IDs; ZONE asset only for current zone
- [ ] Asset ID dedupes in cache (one load per ID; shared in-flight promise)
- [ ] Fallback is an intentional placeholder, visibly distinct from any real entity
- [ ] janitor tracks loader connections / InsertService results / preload threads
- [ ] ValidateCatalogs asserts: required keys exist, zone tag matches a ZoneDef,
      every ZoneDef.allowedMonsterIds entity has a bundle
```

If any box fails, fix before shipping — that gap is a misload path.

## Step 6 — Validate at startup

Extend `src/server/Data/Battle/ValidateCatalogs.luau` so the assertions in the checklist run at boot. Misloads should fail validation, not surface to a player.

## Anti-patterns

- Hardcoding three giant static ID arrays (PROFILE/EVENT must be resolved per session).
- Loading the whole EVENT batch at join "just in case".
- Client downloading models for inventory the player doesn't own.
- Separate loaders per batch with no shared cache/dedupe.
- Revealing a mesh/slot on a code path that skips the readiness gate.
