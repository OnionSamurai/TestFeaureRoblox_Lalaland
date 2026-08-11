---
title: "CoreLog — Battle Content Suite (IDs, catalogs, modifiers)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
  - game/profile
packages:
  - janitor
  - profileservice
  - sift
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
  - "[[Tooling/package-docs/profileservice]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Session / network cleanup.

> [!abstract]- sift
> **Why:** Battle collections.

> [!abstract]- profileservice
> **Why:** Content ownership / persistence.

Index: **`[[Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Tooling/package-docs/profileservice]] · index: [[Tooling/package-docs/PACKAGES_OVERVIEW]]
# CoreLog — Battle Content Suite (IDs, catalogs, modifiers)

**Purpose:** Define a scalable content "suite" for battle systems: cards, monsters, summons, equipment, spells, and time-limited boosts.  
This document is the source-of-truth spec before implementation.

**Scale target:** 100+ spells, 200+ monster variants, 100+ equipment, 100+ summons.

---

## 1. What "suite" means here

The battle content suite is a layered model with clear ownership:

1. **Catalog layer (global, static):** what exists in the whole game.
2. **Profile/loadout layer (player, server authority):** what this player owns/equips.
3. **Runtime battle layer (derived):** what is active in this match right now.

Avoid a single giant "sheet" that mixes all layers.

---

## 2. ID-first registries (global available list)

Every content type uses **ID + Def table**:

- `CardDefs[cardId]`
- `MonsterDefs[monsterId]`
- `SpellDefs[spellId]`
- `EquipmentDefs[equipmentId]`
- `SummonDefs[summonId]`
- `ModifierDefs[modifierId]`
- `ItemDefs[itemId]` (**shared view registry** for inventory UI + drop tables)

Rules:

- IDs are stable and referenced everywhere else.
- Defs are immutable/static at runtime.
- Cross-references use IDs (`monster.spellIds`, `equipment.grantsModifierIds`, etc.).

---

## 3. Player/server ownership (subset list)

Player profile stores **subset + progression**, not copied defs:

- owned/equipped cards, summons, monsters, equipment (all by ID)
- progression values (levels, rank, ascension, talents)
- active timed boosts (modifier instances)

This is the "what this player has active" layer.

---

## 4. Modifier system (single pipeline for boosts/debuffs)

### 4.1 Modifier Def

`ModifierDef` represents a reusable effect template:

- `modifierId`
- `targetScope` (e.g. `player`, `enemyMonster`, `reward`)
- `stat` (e.g. `hp`, `atk`, `cooldown`, `goldGain`, `expGain`, `coldResist`)
- `op` (`add`, `mul`, `override`, `clampMin`, `clampMax`)
- `value`
- optional conditions (`battleMode`, tags, element, etc.)

### 4.2 Modifier Instance

`ModifierInstance` is runtime attachment:

- `instanceId`
- `modifierId`
- `appliedAtServerTime`
- `durationSec` (0 or nil means permanent while attached)
- optional source metadata (`shop_boost`, `consumable`, `event`)

### 4.3 Time-limited buffs

Example: 30-minute boost

- server adds a `ModifierInstance` with `durationSec = 1800`
- server computes remaining time using `Workspace:GetServerTimeNow()`
- expired instance is removed or ignored by evaluator

---

## 5. Stat build order (deterministic)

Apply modifiers in fixed order:

1. Base from def
2. Additive (`add`)
3. Multiplicative (`mul`)
4. Override / clamps
5. Final rounding rules

Deterministic order prevents stacking bugs and makes balancing reproducible.

---

## 6. Card identity model

- `cardId`: static template from `CardDefs`.
- `cardInstanceId`: runtime instance in hand/deck flow.

Runtime hand tracks `cardInstanceId` + `cardId` reference fields.

---

## 7. Folder layout (phase target)

**Rojo map (this repo):** `src/server` → `ServerScriptService.Server` (server-only).  
`src/shared` → `ReplicatedStorage.Shared` (replicated; **treat as public** to exploit-aware clients).

### 7.1 Authoritative vs view (decision note — 2026-04-06)

- **Anything that changes combat, economy, cooldowns, damage formulas, or modifier math** must live under **`src/server/...`** and be required **only from server** code. Clients must not be able to substitute those numbers as source of truth.
- **`ReplicatedStorage.Shared`** is fine for **UI/view**: labels, descriptions, icon keys, cosmetic hints. Optional: replicate **resolved** numbers from server when the HUD needs them (snapshot / attributes), not full secret tables.
- **Validation rule:** remotes carry **intent** (IDs, targets, request tokens). Server resolves defs from server catalogs + session state (cooldowns, energy, ownership), never trusts client-sent tunings.

### 7.2 Target layout (hardened)

**Authoritative (server-only)** — **current layout:**

- `src/server/Battle/Data/<Card|Spell|Monster|Summon|Equipment|Modifier>/`
  - **One ModuleScript per entity** (e.g. `Data/Card/mock_strike.luau` returns a plain table).
  - **`Registry.luau`** in that folder aggregates: builds `byId`, exposes `get`, `DEFS`, and `allIds` (except Modifier: `get` + `DEFS` only).
- `src/server/Battle/Data/CatalogIndex.luau` — `require(Data.<Kind>.Registry)` for each kind; `exists(kind, id)` for validation.

**Add content:** create a new sibling module, then add one `require(parent:WaitForChild("…"))` line to that folder’s `Registry` `sources` list (list order = `allIds` order).

**Shared (optional, non-authoritative)**:

- `src/shared/Battle/View/Equipment/`, `View/Spell/`, … — display-only fields keyed by same IDs
- `src/shared/Items/Registry.luau` — **item view registry** (labels/categories/icons); server still owns reward math

**Shared (safe to keep shared)** — no hidden economy:

- `src/shared/Battle/Types.luau` — plain data shapes
- `src/shared/Battle/Modifiers/Evaluator.luau` — **pure math**; same formula can run on server; **inputs** (rows, base stats) come from server-owned defs

**Implemented:** authoritative data under `src/server/Battle/Data/` only (no `ReplicatedStorage` catalogs). Flat `*Defs.luau` files were replaced by folder + `Registry` pattern. `src/shared/Battle/Data/` remains removed; optional `src/shared/Battle/View/` later.

**Also:**

- `src/shared/Battle/Modifiers/` — runtime types + evaluator helpers (pure math); server supplies rows from server defs.
- `src/server/Battle/` (non-Data) — session, networking, profile/loadout assembly; requires authoritative `Data` modules.

---

## 8. Initial implementation scope (this iteration)

1. Server-only typed catalogs under `src/server/Battle/Data/`.
2. Keep existing mock flow; `MockCardCatalog` proxies server `CardDefs`.
3. Timed reward modifier evaluation (gold/exp multipliers) + equipment → modifier attachment.
4. Keep networking stable (`BattleStateUpdated`, `BattlePlayCard` unchanged in shape for now).

---

## 9. Example mapping from design statements

- "Monster A ATK X, cooldown X, has spell Y" -> `MonsterDefs[monsterId]`
- "This battle has x2 HP + cold resist" -> `ModifierInstance` attached in session, resolved into battle runtime values
- "Enemy gold /2" -> reward-scope modifier (`op = mul`, `value = 0.5`)
- "Character EXP x2 for 30 min" -> player/reward modifier instance with expiry

---

## 10. Notes for future migration

- Start with a small mock catalog now, then split by category when entries grow.
- ProfileService integration should store IDs and modifier instances only.
- Client receives only necessary resolved/bounded data for HUD and UX.

---

## 11. Done to date (inventory)

Recorded here so design ↔ code stay aligned. **As of 2026-04-06.**

### 11.1 Specification & docs

- This CoreLog (`Battle-Content-Suite.md`): layered suite (catalog / profile / runtime), ID-first defs, modifier model, stat order, authority split vs `ReplicatedStorage`.
- Cross-links still valid from [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md), [Keypointv1.md](Keypointv1.md) for mock scope; update those checklists when combat pipeline grows beyond mock.

### 11.2 Server-authoritative catalogs

- **Location:** `src/server/Battle/Data/`
- **Layout:** `Data/<Kind>/*.luau` per entry + `Data/<Kind>/Registry.luau` + `Data/CatalogIndex.luau`
- **Rule:** server code requires `script.Parent.Data.CatalogIndex` (or `Data.<Kind>.Registry`); catalogs are **not** under `ReplicatedStorage.Shared`.
- **Migration completed:** previous `src/shared/Battle/Data/*` removed; flat `*Defs.luau` on server replaced by folder registries.

### 11.3 Shared (non-secret) building blocks

- `src/shared/Battle/Types.luau` — hand/snapshot payload shapes.
- `src/shared/Battle/EffectiveStats.luau` — e.g. `effectiveHandMax`.
- `src/shared/Battle/Modifiers/Evaluator.luau` — deterministic `add → mul → override → clampMin → clampMax`.
- `src/shared/Battle/Modifiers/Runtime.luau` — `ModifierInstance`, expiry check, `activeRowsByScope`.

### 11.4 Mock battle wiring (uses server catalogs)

- `src/server/Battle/MockCardCatalog.luau` — thin proxy to server `CardDefs` via `CatalogIndex`.
- `src/server/Battle/MockPlayerSheet.luau` — energy/hand baseline + `rewardModifierInstances` + `equippedEquipmentIds`.
- `src/server/Battle/BattleSessionMock.luau` — merges **explicit** reward modifier instances with **equipment-granted** modifiers; `getRewardMultipliers()` for `goldGain` / `expGain` multipliers.
- `src/server/Battle/BattleNetwork.luau` — starts session; logs resolved reward multipliers (debug visibility).
- Remotes unchanged for v1: see `src/server/Remotes/init.luau` (`BattleEnterTest`, `BattleStateUpdated`, etc.).

### 11.5 Roadmap status (rolling)

**Now wired in code:** `ValidateCatalogs` boot check; `GeneratorBuild` + summon pools; encounter HP with `enemyMonster` modifiers; `battleTargetId` / displayName / id target validation + card damage stub; `BattleCastSpell` + server cooldown map + snapshot `spellCooldowns`; `BattleProfile` + `Profile.Data.Battle` template; snapshot `monsterPreview` / `rewardPreview`; client HUD strip + keys 1–3 for spells; `Data/Card/Mock/` registry split.

**Still shallow / next depth:** 3D spawn setting `BattleTargetId` attribute; full damage pipeline; Profile ownership hardening beyond mock fields; deltas + richer View (tooltips using `View/CardFlavor`); AI spell selection.

---

## 12. Planned improvements (what + how)

Prioritize in roughly this order for a coherent vertical slice.

### 12.1 Client `View` layer (display-only)

- **What:** Rich UI (icons, flavor text, rarity color) without replicating full server stat tables.
- **How:** Add `src/shared/Battle/View/<Card|Spell|Equipment|...>/` (or one `ViewDefs` keyed by ID). Store only **cosmetic / non-authoritative** fields. For numbers the player is allowed to see, **either** duplicate safe display values **or** add fields to `BattleStatePayload` / dedicated replication events from server.

### 12.2 Apply `enemyMonster` modifiers in combat

- **What:** Equipment/modifiers with scope `enemyMonster` (e.g. HP ×2, cold resist) must affect **runtime enemy stats**, not only sit in `ModifierDefs`.
- **How:** On encounter spawn, load `MonsterDefs.get(monsterId)` → base stats → collect active `enemyMonster` rows from session/encounter modifier instances → run `ModifierEvaluator.evaluate` → store result on server-side enemy actor / registry. Damage pipeline reads **resolved** stats only.

### 12.3 Spell cooldowns & cast validation

- **What:** Server is source of truth for cooldown duration and ready times.
- **How:** Per-session map `nextReadyAtBySpellKey[entityId][spellId] = serverTime`. On cast intent remote: resolve `SpellDefs.get` on server, check `Workspace:GetServerTimeNow()`, reject if early, on accept set next ready time from **server** `cooldownSec`. Client shows UI from replicated remaining time or periodic sync.

### 12.4 Card / ownership / loadout validation

- **What:** Playing a card or equipping loadout must verify the player **owns** that content (ProfileService or session inventory).
- **How:** Extend profile schema to store owned `cardId` / equipment IDs; on `BattlePlayCard` and on battle enter, server builds legal pools from profile + encounter rules; reject out-of-pool `defId` / instance fraud.

### 12.5 Content integrity pass (fail fast)

- **What:** Broken links (monster references missing spell, equipment references missing modifier) surface at Studio boot or dedicated test job, not mid-fight.
- **How:** `Server/Battle/Data/ValidateCatalogs.luau` (server-only): iterate `MonsterDefs` `spellIds` → `SpellDefs.get`; `EquipmentDefs` `grantsModifierIds` → `ModifierDefs.get`; `SummonDefs` `poolCardIds` → `CardDefs.get`. Call once from `Main.server` after requires.

**Update (2026-04-08):** `ValidateCatalogs` now also validates monster `lootTable[].itemId` against the shared Item registry (skips `"none"`).

---

## 13. Items + Inventory (2026-04-08)

### 13.1 Item registry (shared view)

- **Location:** `src/shared/Items/Registry.luau`
- **Purpose:** stable `itemId` namespace + category + labels for UI.
- **Categories:** `"utility"` and `"craft"` (extendable).
- **Rule:** monsters and reward code reference **item IDs**, not ad-hoc strings.

### 13.2 Monster drop fields (authoritative data lives with monsters)

Monsters may define:

- `killRewardGold`, `killRewardExp`
- `lootPickCount` (**multi-roll** count per kill, e.g. 4)
- `lootTable = { { itemId, weight }, ... }` with `"none"` as an explicit “no item” outcome

### 13.3 Inventory persistence shape

Profile stores:

- `Coins` (gold)
- `Experience` (exp)
- `ItemStash: { [itemId]: number }` (stack counts)

This keeps inventory scalable: add new item defs without changing schema.

### 12.6 Split large registries

- **What:** Hundreds of cards in one folder or one `Registry` list gets noisy.
- **How:** Subfolders per set (e.g. `Data/Card/Mock/`, `Data/Card/Set01/`) each with a small `Registry`, then `Data/Card/Registry.luau` requires sub-registries and concatenates `DEFS` / merged `byId`. Alternatively codegen the `sources` list from a build step.

### 12.7 Snapshot / UX extensions (optional)

- **What:** HUD shows active boosts, enemy HP after modifiers, or reward preview.
- **How:** Extend `Types.BattleStatePayload` (bump version or add optional fields) **only** with bounded fields server agrees to show; throttle frequency per [Keypointv1.md](Keypointv1.md) bandwidth notes.

### 12.8 Targeting & exploit resistance

- **What:** Stable target IDs, range/LoS, rate limits — see [Keypointv1.md §3](Keypointv1.md) and [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) if present.
- **How:** Server registry of `battleEntityId` → monster instance; remote sends id not `Name`; validate membership each play.

### 12.9 Active vs Reserve enemies (scale control)

- **What:** Keep large world encounters readable/perf-safe by splitting enemies into:
  - **Active**: currently targetable + acting in combat loop.
  - **Reserve**: linked to session but inactive until promoted.
- **Why:** prevents unbounded enemy action loops when many scene monsters match one start filter.
- **How (recommended):**
  1. Enforce `MAX_ACTIVE_ENEMIES` (starter: 4) on server session build.
  2. Keep start target first, then deterministic ordering for the rest.
  3. Truncate extras into reserve list.
  4. On active death, promote one reserve enemy to active and replicate snapshot update.
- **Party note:** compute cap from party size (e.g. `min(4, partySize)`), then tune with attack budget.

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-06 | Initial content suite spec for IDs, catalogs, timed modifiers, and deterministic stat build order. |
| 2026-04-06 | §7: Authority split — authoritative `Data` under `src/server/Battle/Data/`; shared `View` optional; Rojo `ReplicatedStorage` = public note. |
| 2026-04-06 | Migration: catalogs moved from `src/shared/Battle/Data/` to `src/server/Battle/Data/`; server requires `script.Parent.Data.CatalogIndex`. |
| 2026-04-06 | §11–§12: Inventory of completed work + planned improvements with concrete “how” steps. |
| 2026-04-06 | Data layout: per-kind folders (`Card/`, `Spell/`, …) with one module per entity + `Registry.luau`; removed flat `*Defs.luau` under `Data/`. |
