---
title: "CoreLog — Keypoint v1 (battle mock, real testing)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
packages:
  - janitor
  - profileservice
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
  - "[[Tooling/package-docs/janitor]]"
  - "[[Tooling/package-docs/profileservice]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** `CardHand` bootstrap.

> [!abstract]- profileservice
> **Why:** Full persistence deferred in v1 mock.

Index: **`[[Feature/Game-Features-Package-Map]]`**

> [!abstract] Wally packages in scope
> [[Tooling/package-docs/janitor]] · [[Tooling/package-docs/profileservice]] · index: [[Tooling/package-docs/PACKAGES_OVERVIEW]]
# CoreLog — Keypoint v1 (battle mock, real testing)

**Purpose:** Lock scope and known tradeoffs for **Version 1** of the battle mock so Studio playtests match design intent. This is the checkpoint before ProfileService, real combat resolution, or production hardening.

> [!warning] Design ahead of mock (2026-06)
> **Target combat design** (authoritative in [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md)): **summon-owned deck rotation** (≥20, ≤3 dup), **draw/discard piles**, **`handMax` 1–2 per summon**, **single Active wheel**, **combat energy regen in fight**. **This mock** still implements **legacy** weighted pools, **`handMax` 4**, and **dual generators** until migrated — do not treat mock behavior as final product rules.

**Aligns with:** [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) (sheets, hand clip, play flow, card runtime façade) and the implementation plan *Battle mock architecture + wheels, energy, cost UI, play on monster*.

---

## 1. What v1 is for

- **Real structure, fake data:** server-owned `PlayerBattleSheet`, **two** generators (**character pool** + **summon pet**), `CardCatalog` + card instances in hand, `HandService` with **`seq`** and dynamic **`handMax`**. Consumers stay stable when mocks swap to real data later.
- **End-to-end test:** enter battle → server snapshots → **full opening hand** + hand / energy / wheels update → drag card to **monster-tagged** target → **`BattlePlayCard`** → server validates → spend energy, remove card, bump **`seq`**, replicate snapshot → client applies (no optimistic hand removal).
- **UI:** per-card **cost** (1–2), **energy regen** feedback, **two** generator wheels, deck / hand cap from snapshot.
- **Starter tuning:** `handMax` **4**, enter battle with **full hand**, **energy 3 / max 10**, **+1 energy every 2 s** — see [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md).

---

## 2. Networking (v1 shape)

| Remote (illustrative names) | Direction | Role |
|----------------------------|-----------|------|
| `BattleEnterTest` | C→S | Start mock session; first snapshot |
| `BattleStateUpdated` | S→C | Hand, `handMax`, `seq`, energy fields, wheels, optional `drawWave` |
| `BattlePlayCard` | C→S | `requestId`, `cardInstanceId`, target identifier |

**Authority:** single writer on server per battle session; client sends **intent** only.

---

## 3. Accepted limitations (historical checkpoint)

These are **intentional** for v1; document upgrades before scaling or shipping broadly.

| Area | v1 choice | Risk | Upgrade path |
|------|-----------|------|--------------|
| **Target validation** | **Historical prototype:** target by name/string from client raycast | Duplicate names, weak cheat resistance | **Resolved direction (current):** unique target id (`MonsterId`/`BattleTargetId`) + server registry validation |
| **Snapshot payload** | **Full hand** on each material update | Bandwidth / apply cost if updates get frequent or hands grow large | **Deltas** + monotonic **`seq`**; coalesce ticks; throttle non-hand fields |
| **Session tick** | **`RunService.Heartbeat`** (or stepped accumulator) per mock session | Many simultaneous sessions could add frame cost | **Per-player session table**; stagger or cap work per frame; fixed step for generators/regen |
| **Rate limiting** | Light or TODO in prototype | Remote spam | Per-player caps on `BattlePlayCard` / enter |

### 3.1 Targeting upgrade path (now adopted)

The historical row above is for traceability only. Current design (stable id, registry checks, optional range/LoS, client UX for clutter) is locked in [Card-Summon-Battle-Core.md §12](Card-Summon-Battle-Core.md#12-targeting-identity-server-validation-and-ux).

**In short:**

1. **Identity:** each targetable enemy gets a **unique battle id** (e.g. attribute `MonsterId`); `BattlePlayCard` sends that id, not `Name`.
2. **Server:** **registry** per encounter/session; validate membership, alive, then optional **range** and **line-of-sight**; reject with a reason the client can show.
3. **Client UX:** **outline/highlight** on implied target, **tab** (or equivalent) to cycle targets, optional **nameplate/list** pick — reduces wrong raycast hits when many models overlap.

**Related (not blocking v1):** reject UX when server says no; cleanup session on disconnect / `BattleExitTest`; cost and defs **always** validated from **server** catalog, never client-sent cost.

---

## 4. Success criteria for “real testing”

- Entering battle test shows **server-driven** hand state (**opening hand full** to `handMax`; further cards from armed generators; optional `drawWave` if used later for batch deals).
- Playing a card on a valid target reduces **energy** and removes the **instance** from hand only after snapshot.
- Energy regen and **two wheels** advance over time without desyncing **`seq`** semantics.
- Leaving battle tears down client UI and (when implemented) server stops ticking that session.

---

## 5. After v1 (pointer only)

- **Targeting:** stable target id + server registry + optional range/LoS; client targeting UX — see [Card-Summon-Battle-Core.md §12](Card-Summon-Battle-Core.md#12-targeting-identity-server-validation-and-ux).
- Broader combat rules (damage pipelines, statuses) once targets are authoritative.
- Snapshot deltas / versioning field on payload.
- ProfileService-backed sheets; real card resolution.
- Optional VFX (e.g. pet-adjacent parts per generator) driven by same source ids — cosmetic, separate from this checkpoint.

---

## 6. Companion docs

- [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) — full design.
- [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md) — default energy, hand size, opening deal, pool cost bands, momentum.
- [Progression-Loop-And-Battle-Stacks.md](Progression-Loop-And-Battle-Stacks.md) — meta loop, permanent upgrades, stack combat, content ladder.
- [Hand-Drag-And-Card-Add.md](Hand-Drag-And-Card-Add.md) — drag, draw waves, hand mutations.

---

## 7. Do we have everything in place?

**Baseline v1 is implemented in code** (shared types, server mock session, remotes, client store + bootstrap + play flow, cost badge, energy regen ring, **two** generator wheels). Remaining polish: stricter monster target validation, client feedback on rejected plays, optional doc cross-links in Core/Hand-Drag.

---

## 7.1 Current Feature Snapshot (2026-04-07)

### Feature (now)

- **World-authored target linkage:** battle enter reads world `BattleTargetId` / `MonsterId` hint from the interacted start source, server validates/sanitizes, then binds session targets.
- **Multi-target session payload:** `BattleStatePayload` now includes session/owner fields and `enemies[]` with unique `battleTargetId`.
- **Per-target play validation:** server resolves card plays against `enemyByTargetId` instead of one generic monster string.
- **Multi-billboard HUD + drag debug:** world HUD can render per enemy row; drag shows live target id for debugging.

### Priority (next)

1. **Battle cap + reserve model** (recommended): cap active enemies (e.g. 4), place extras in reserve queue.
2. **Promotion flow:** when active enemy dies, promote one reserve enemy to active.
3. **Server-only deterministic selection:** start target first, then nearest/ordered candidates, truncate extras.
4. **Party scaling policy:** active cap and attack budget based on party size.

### Code components touched

- **Server:** `BattleNetwork.luau`, `BattleSessionMock.luau`, `Remotes/init.luau`
- **Client battle entry/test:** `client_mocktest/battle/BattleModeHarnessMocktest.client.luau` (mocktest), `bootstrap/CardHand.luau` (prod)
- **Client combat UI/targeting:** `HandSessionStore.luau`, `HandApp.luau`, `MonsterEncounterHost.luau`, `MonsterWorldHud.luau`, `BattleDamageVizClient.luau`
- **Shared payloads:** `shared/Battle/Types.luau`

### Challenges observed

- Scene hierarchy ambiguity (shared Model shells, duplicate names) can collapse two tags into one effective host.
- If too many world-tagged enemies match a start filter, session size grows without a hard cap.
- Runtime combat fairness for large groups needs attack budgeting; otherwise damage spikes are hard to read/defend.
- Visual parity and action parity must remain aligned (HUD-only rows vs truly active attackers).

---

## 7.2 Reward + Inventory Snapshot (2026-04-08)

### Feature (now)

- **JumpCoin removed:** coin gain is no longer tied to jump; rewards come from **monster defeats**.
- **Per-enemy kill rewards (server-authoritative):**
  - Each enemy row (unique `battleTargetId`) triggers exactly **one** reward grant when HP reaches 0.
  - Rewards include **Gold**, **Exp**, and **weighted item drops** (multi-roll).
- **Multi-roll weighted loot:** each monster config sets `lootPickCount` (e.g. 4); each roll selects one entry by weight and may be `"none"` (no item for that roll).
- **Profile-backed inventory:** `profile.Data.ItemStash[itemId] += count` for each drop.
- **Leaderstats visibility:** server publishes `Gold` (Coins) and `Exp` (Experience) via `leaderstats` for quick verification in Studio.
- **Inventory UI (non-battle):** a small bottom-right **Bag** button toggles the inventory panel; button auto-hides in battle.

### Remotes added/updated

- `MonsterRewardsEarned` (S→C): per-kill summary `(gold, exp, items[])` (for UI/toasts later).
- `GetInventory` (C→S, RemoteFunction): returns `{ coins, experience, itemStash }`.
- `InventoryUpdated` (S→C): pushes the same payload after reward changes / profile load.
- Removed: `JumpForCoins`.

### Code components touched

- **Shared:** `src/shared/Items/Registry.luau`, `src/shared/Battle/MonsterLootRoll.luau`
- **Server:** `src/server/Battle/MonsterRewardGrant.luau`, `src/server/bootstrap/Inventory/Inventory.luau`, `src/server/bootstrap/Economy/Coin.luau`, `src/server/bootstrap/Core/ProfileService.luau`
- **Client:** `src/client/ui/Inventory/*`, `src/client/bootstrap/InventoryUI.luau`, `src/client/Main.client.luau`

### Debug visibility

- Server prints a per-kill line with **gold/exp/roll count/items** for quick tuning verification.

---

## 8. Completion checklist (code map)

Legend: **Done** = matches v1 intent enough to test · **Partial** = exists but wrong layer or incomplete · **Todo** = not started.

### Shared (`src/shared/Battle/`)

| Item | Status | Notes / target file |
|------|--------|---------------------|
| Plain types (`CardInstance`, `BattleStatePayload`, wheels) | **Done** | [`Types.luau`](../../../src/shared/Battle/Types.luau) |
| `effectiveHandMax(base, extra)` | **Done** | [`EffectiveStats.luau`](../../../src/shared/Battle/EffectiveStats.luau) |

### Server (`src/server/Battle/`)

| Item | Status | Notes / target file |
|------|--------|---------------------|
| Mock card catalog (≥5 defs, cost 1–2) | **Done** | `MockCardCatalog.luau` |
| Mock player sheet (energy, regen, hand cap) | **Done** | `MockPlayerSheet.luau` |
| Mock 2 generators — character + pet (timers, pool roll) | **Done** | `GeneratorBuild.luau` + `Data/Summon` pools |
| `HandService` (ordered instances, `handMax`, `min(N,S)` clip) | **Done** | `HandService.luau` — replication **`seq`** lives on **`BattleSessionMock`**, not on `HandService` |
| `CardManager` façade | **Done** | `CardManager.luau` |
| `BattleSessionMock` (tick regen + wheels + turn-queue delivery + optional `drawWave`) | **Done** | `BattleSessionMock.luau` |
| Session table per player + cleanup + Heartbeat push | **Done** | `BattleNetwork.luau` |
| `OnServerEvent`: enter / exit / play + play cooldown | **Done** | `BattleNetwork.luau` |

### Remotes

| Item | Status | Notes |
|------|--------|--------|
| `BattleEnterTest`, `BattleExitTest`, `BattleStateUpdated`, `BattlePlayCard` | **Done** | [`src/server/Remotes/init.luau`](../../../src/server/Remotes/init.luau) |

### Client

| Item | Status | Notes / file |
|------|--------|----------------|
| Subscribe `BattleStateUpdated` → `applySnapshot` | **Done** | [`CardHand.luau`](../../../src/client/bootstrap/CardHand.luau) bootstrap (Janitor + `OnClientEvent`) |
| Store: `seq`, `handMax`, `defId`/`cost`, energy, `nextEnergyServerTime`, wheels, `drawWave` | **Done** | [`HandSessionStore.luau`](../../../src/client/ui/CardHand/HandSessionStore.luau) |
| Opening hand from server | **Done** | `BattleSessionMock` fills hand to `handMax` at enter; client has no local deal |
| Enter / exit `FireServer` | **Done** | `CardHand.start` / `CardHand.stop` |
| Drag release → `BattlePlayCard` (instanceId + target id payload) | **Done** | [`HandApp.luau`](../../../src/client/ui/CardHand/HandApp.luau) |
| Per-card cost UI (top-left) | **Done** | [`HandCard.luau`](../../../src/client/ui/CardHand/HandCard.luau) |
| Energy regen ring | **Done** | [`HandChrome.luau`](../../../src/client/ui/CardHand/HandChrome.luau) |
| Generator wheels (snapshot-driven count) | **Done** | `HandChrome` top row |
| HUD: `handMax` + energy from store | **Done** | `HandApp` — plays orb still uses `Config.MOCK_PLAYS_*` (**Partial** mock) |

### Optional doc touch-up

| Item | Status | Notes |
|------|--------|--------|
| Remotes + snapshot shape in Hand-Drag or Core §10 | **Todo** | Short paragraph when you want formal cross-link |

**Implemented order:** remotes + shared types → server session + snapshot → client bootstrap + `HandSessionStore.applySnapshot` → `HandApp` play remote → cost + chrome (energy ring + wheels).
