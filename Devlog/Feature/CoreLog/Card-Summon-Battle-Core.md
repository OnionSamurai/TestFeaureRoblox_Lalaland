---
title: "CoreLog — Card, summon, and battle systems (design)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
packages:
  - react
related:
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
  - "[[Tooling/package-docs/react]]"
---

> [!abstract] Wally packages in scope
> [[Tooling/package-docs/react]] · index: [[Tooling/package-docs/PACKAGES_OVERVIEW]]
# CoreLog — Card, summon, and battle systems (design)

**CoreLog** is the feature log for **core combat loop** design: how cards enter the hand, how **summons** supply them, how energy and plays work, and how data is split for testing and anti-cheat.

This doc is the single place to align **gameplay intent**, **server rules**, and **UI behavior** (e.g. cooldown wheels, hand cap).

**Related:** [Progression-Loop-And-Battle-Stacks.md](Progression-Loop-And-Battle-Stacks.md) — simple meta loop (get summons → upgrade → harder content), **permanent vs temporary** progression, and **stack-based** combat depth alongside Strike / Guard / Tactic.

**Starter tuning (energy regen, hand 4, full open hand, two generators):** [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md).

**Targeting (enemy / ally / self / free + summon ally id):** [Battle-Targeting-Reorg-Architecture.md](Battle-Targeting-Reorg-Architecture.md).

**Run roster + active summon switching rules (authoritative v1):** [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

**Battle HP bars (player vs summon HUD + design canvas):** [Battle-HP-Bar-UI.md](Battle-HP-Bar-UI.md).

---

## 0. Scope: battle-only UI (not lobby / default join)

**Card hand, energy, plays/HP chrome, deck limit, and related battle HUD do not exist outside an active battle.** When a player joins the experience in the normal (non-battle) flow, they should **not** see that layer: no hand strip, no energy orb, no deck book, no battle HP/plays readout tied to this system.

- **Mount** battle chrome when the **battle session** starts (server signals or shared state flip to “in combat”).
- **Unmount** (or hide) when the battle ends and the player returns to exploration, hub, or other non-battle modes.
- **Replication / snapshots** elsewhere in this doc (hand list, energy, pool snapshot, `seq`) apply to **battle lifecycle** — e.g. loading into an encounter, mid-fight reconnect, or resume — **not** to “first spawn in the world” unless that spawn is already inside a battle instance.

The client bootstrap should **not** start the card-hand React root on generic `PlayerGui` init; a **battle entry** module (or equivalent) owns `require(.../bootstrap/CardHand).start()` and the matching teardown.

**Update (2026-04-08):** Inventory UI is **non-battle** and is allowed to mount in default join. It uses a small bottom-right **Bag** button; it auto-hides during battle.

**Dev test (mocktest):** `src/client_mocktest/battle/BattleModeHarnessMocktest.client.luau` — tags **`battleradius`** / **`battle`** (enter → `CardHand.start`) and **`battleE`** (exit → `CardHand.stop()`). Gated by `Mocktest_BattleModeHarness`; omitted from `production.project.json`.

---

## 1. Terminology

| Term | Meaning |
|------|--------|
| **Card definition** | Static data: id, cost, type (atk / defend / buff), effect hooks, rarity, etc. |
| **Card instance** | Runtime object in hand (definition + optional battle modifiers). |
| **Card pool** | Set of definitions a **generator** may roll this battle (character pool, summon pet pool — see snapshot). |
| **Generator** | Battle-time producer: cooldown cycle → weighted pick → **offer** cards to the hand pipeline (one wheel per source). |
| **Summon (pet)** | Optional focused identity; in the current direction, **one** pet generator complements the **player character** generator. |
| **Hand** | Player’s current card instances (capped). |
| **Energy** | Spendable resource to **play** a card; regen on a timer. |

We avoid calling generator output a classic 60-card **deck** unless you add shuffle-draw later. Default model: **pools generate into the hand** under shared rules (clip + delivery order).

---

## 2. Player sheet vs summon sheet (base + extra)

### 2.1 Shared pattern

| Layer | Scope | Examples |
|--------|--------|----------|
| **Base (permanent)** | Profile / save / innate growth | Default max energy, default regen interval, innate type boosts |
| **Extra (battle)** | Cleared end of battle | Temp buffs, fight-only haste, debuffs |

**Battle-effective value:** document one function per stat, e.g. `effective = f(base, extra)` (start additive; add multipliers later). All systems read **effective** values during battle, not scattered formulas.

### 2.2 Player battle sheet (minimal v1)

- **Energy:** `maxEnergy`, `currentEnergy`, **regen interval** — starter default **+1 energy every 2 s**, `maxEnergy = 10`, battle enter `currentEnergy = 3` (tunable per [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md)).
- **Hand:** base cap **4** (starter); **opening deal** fills to `handMax` on encounter start (server-authoritative).
- **Type boosts:** **atk**, **defend**, **buff** — flat modifiers for card resolution (start at 0).
- **Cooldown modifiers:** affect energy regen (and later, per-type cooldowns if split).

### 2.3 Battle opening (encounter start)

- **Server** fills hand to **cap** from a defined distribution (union of legal pool ids, weighted table, or tutorial script).
- **Generators** typically begin at **progress 0** / not armed unless a mutator says otherwise.
- Separates **opening tempo** from **ongoing wheel** pressure; avoids “empty hand wait” if design wants immediate agency.

### 2.4 Summon profile (persistent)

- **Innate:** identity, baseline generator stats, flavor.
- **Card list:** unlocked definitions; **upgrades** / evolutions **mostly outside battle**; battle may apply **temporary** modifiers only if explicitly designed.
- **Meta progression:** unlock new ids, permanent upgrade tiers (save-backed).

### 2.5 Summon / generator battle sheet (runtime)

- **Effective generator stats:** cycle duration, **cards per cycle** (or rate), weights.
- **Runtime fields for sync/UI:** normalized wheel progress, **ready state** (cycle complete, waiting for hand space), **`readyCompletedAt`** (ordering), draw index for RNG.

### 2.6 Combat summon unit — what exists vs not yet (2026-04-18)

This subsection tracks **authoritative battle summons** (HP, ally heals, snapshot) separately from **generator / card-pool “summon”** (§2.5, pet wheels). Cross-link: **[Battle-Targeting-Reorg-Architecture.md](Battle-Targeting-Reorg-Architecture.md)** — `summonEntityId` ally payloads and client ray rules.

For v1 interaction rules between roster switching, owner-bound cards, and enemy retarget behavior, use **[Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md)** as the source of truth.

#### Implemented (in repo)

| Area | Detail |
|------|--------|
| **Data** | `SummonDef` extended with optional `combatHpMax`, `innateRegenPerSec`, `innateAbilityId`, `visualRigAssetId` (`src/server/Data/Battle/Summon/Registry.luau` + per-def modules). Example: `summon_starter_fox` — 120 HP, 3 HP/s regen, `innateAbilityId = "fox_vigor"`. |
| **Session** | On battle start, one summon row is created from the owning player sheet’s `activeSummonId` (`BattleSession`): `summonEntityId`, `ownerUserId`, HP, replicated in snapshot as `summons[]`. Innate regen ticks in `BattleSession:update` (seq bumps when integer HP changes). |
| **Types / snapshot** | `Types.SummonSnapshot`, `BattleStatePayload.summons` (`src/shared/Battle/Types.luau`). |
| **Ally targeting + heals** | Payload `summonEntityId` + `selectionKind = "ally"`; `TargetResolver` resolves party-owned or self-owned summon; `StateManager.applyHealToResolvedTarget` applies heal to summon HP (`mock_heal` + `Self+Allies` works on summon orb). |
| **Client UX** | `HandSessionStore`: `summons`, `summonByEntityId`, `summonHealIdSet` (self + party `allyUserIds` owners so **teammates can heal friendly summons** when party data is present). `ClientTargetSystem.resolveFriendlySummonUnderMouse` — ray vs tag **`summon`** + attributes (not tag `ally`, to stay distinct from dev mocktest ally-tag). `HandApp` pick order: player ally → summon → optional mocktest ally-tag. |
| **Visual (replicated)** | `SummonWorldVisuals` (server) + `SummonFollowerLayout` (shared math) — `Workspace.SummonWorldVisuals` parts replicate to **all** clients; ambient `ambient_<userId>` when not in battle; battle uses live `session.summons` ids. |

#### Not implemented yet (design intent or follow-ups)

| Area | Detail |
|------|--------|
| **Party multi-owner** | Only the **session owner’s** `activeSummonId` is spawned today. Merging **each participant’s** summon when `BattleNetwork` builds a party session (multiple sheets / profiles) is still open. |
| **Damage / enemy skills vs summons** | No `enemyTargetId`-style resolution onto summons; monsters still use `enemyByTargetId` only. PvP / “enemy summon” faction targeting not wired. |
| **Innate beyond regen** | `innateAbilityId` is stored and replicated; no separate passive executor (buffs, procs, cooldowns) besides numeric regen from def. |
| **Real rig + animations** | `visualRigAssetId` reserved; no `InsertService` / preload pipeline or `Animator` hookup yet (placeholder **server** ball only). |
| **Streaming / LOD** | Orbs are always parented `Workspace`; with heavy streaming, consider anchoring near owners or throttling updates for far players. |
| **Range / LoS for summon heals** | Same gap as §12 for players — not enforced for summon picks yet. |
| **Summon death / defeat semantics** | HP can hit 0 (server-driven transparency on orb); no reward/kill hook or encounter logic tied to summon death. |

---

## 3. Hand capacity and generation (overflow)

### 3.1 Hand cap clips delivery (no leftover queue)

When a cycle would add **N** cards and only **S** slots are empty:

- Deliver **`k = min(N, S)`** cards only.
- The remaining **`N - k`** from that **same delivery** are **not stored** — no summon-side queue, no banked second card from that tick.

**Example:** Hand has **1** free slot; summon cycle grants **2** cards → player receives **1**; the second is **discarded** for that cycle.

### 3.2 Cooldown wheel and “banked readiness” (cycle complete, hand full)

Separate **progress** from **delivery**:

1. **Progress** fills over the cycle (e.g. 2s) — UI wheel.
2. While **hand has room** and the cycle completes: roll **weighted** card(s), apply **clip rule** above, then reset/restart cycle per product rules.
3. While **hand is full**: designer choice — either **pause progress** mid-fill, or **allow wheel to finish** and enter **ready** state (wheel stays full) **without** placing cards until space exists.

**Recommended:** allow completion → **ready** flag + timestamp **`readyCompletedAt`**; **no cards** enter hand until `emptySlots > 0`. On space, run **delivery** with clip rule, then clear ready and restart cycle.

This matches “wheel stays full until there is space” **without** queuing partial cards from a single delivery (clip still applies when delivery finally runs).

### 3.3 Multiple generators — priority when several are ready

When hand opens and **multiple** sources (e.g. **character pool** + **summon pet**) are **ready** (completed cycle, cards not yet delivered):

1. **Primary sort:** `readyCompletedAt` **ascending** (who became ready **first** wins).
2. **Tie** (same tick / timestamp): **server** picks deterministic tie-break (e.g. generator id order) **or** one draw from seeded RNG — replicate result so client matches.

Mock uses **round-robin** `deliveryTurnOrder` instead of timestamps; product may standardize on one approach.

Only the **server** finalizes order; client **displays** from replicated state.

---

## 4. Randomness (rarity weights)

- Pool entries: `{ cardId, weight }` (rarity drives weight).
- **Server-only** roll; use **battle seed** + **monotonic draw index** for reproducibility and tests.
- **Tests:** inject fixed RNG → expect exact sequence of ids.

---

## 5. Pool snapshot (single source of truth per battle)

At **battle start**, server builds **one snapshot** per **generator** / pool source (or one global table keyed by source id):

- “These **definition ids** can be rolled this fight,” after unlocks/story/bans.

**Why:** avoids half the fight using old pool and half new; simplifies anti-cheat (“client can’t play an id not in snapshot”); simplifies tests.

Mid-fight pool changes are **optional** only if you **bump pool revision** and replicate it.

---

## 6. Use-card system

- Validate: **energy ≥ cost**, card still in hand, **valid targets** (identity and rules — see **§12**).
- Spend energy, remove instance, dispatch effect (server-authoritative).
- **Idempotency:** client sends `requestId` + `cardInstanceId` (or slot + battle revision); server ignores duplicates.

Implementation should delegate **effect application** to the **card runtime** (see §7), not duplicate rules in UI or scattered scripts.

---

## 7. Card runtime (card manager façade)

A **card runtime** (single façade or thin orchestrator) is recommended once you have multiple effect types and targets. It centralizes how **definitions become instances** and how **plays change the world**.

### 7.1 Responsibilities (good fit)

- **Materialize:** summon produced `cardDefId` → load from **catalog** → validate against **battle snapshot** → create **card instance** (id, modifiers) → hand pipeline (`HandService` add with clip rules).
- **Play pipeline:** validate energy + hand membership + targets → spend energy → remove instance → **route effect** to player stats, **friendly summons**, or **enemies** as defined by the card.
- **Single rules surface:** snapshot checks, instance ids, deduplication hooks for networking.

### 7.2 Split to avoid a god-object

| Piece | Role |
|--------|------|
| **CardCatalog / definitions** | Static: id → cost, type, effect key, rarity weight |
| **CardFactory** | `createInstance(defId, modifiers)` |
| **HandService** | Add/remove, `min(N,S)` clip |
| **PlayResolver** | Validate + spend + call effect dispatcher |
| **EffectRouter / handlers** | Per effect: mutate player sheet, summon sheet, enemy HP, etc. |

Callers (battle tick, remotes) use one **`CardRuntime`** (or `CardManager`) module that **composes** the above; it should **not** own energy regen math, summon cooldown stepping, or enemy AI — those stay separate services it **invokes**.

### 7.3 Data flow (summon → hand → play)

1. **Summon generator** outputs `cardDefId` (after weighted roll).
2. **CardRuntime** validates id ∈ snapshot, builds instance, pushes to **HandService**.
3. Player requests play → **PlayResolver** → **EffectRouter** applies to the correct **faction** (self / summon / enemy).

### 7.4 When to skip for now

If the only behavior is logging “use card,” a single **PlayCard** function is enough. Add the façade when multiple effects and target types exist.

---

## 8. Anti-cheat and performance (practice)

| Area | Practice |
|------|----------|
| **Authority** | Generation, energy regen, hand contents, plays — **server** |
| **Client** | Prediction / animation; **reconcile** to server state |
| **Replication** | Prefer **event** or low-rate sync (e.g. energy, hand revision); avoid every-frame full hand unless needed |
| **Wheels** | Replicate **progress** and **ready** flags, or **end times**; client interpolates locally |

---

## 9. Modular testing (parts)

| Module | Test in isolation |
|--------|-------------------|
| **Card definitions** | Schema, cost, types |
| **Energy** | Regen intervals, cap, modifiers from sheet |
| **Hand** | Add/remove, `min(N,S)` clip |
| **Weighted draw** | Fixed RNG → known ids |
| **Loot rolls (items)** | Multi-roll weights + `"none"` outcomes; fixed RNG → known sequences |
| **Inventory merge** | `ItemStash[itemId] += count` behavior; category filtering is view-only |
| **Summon generator** | Cycle completion, ready timestamps, delivery when slots open |
| **Dispatcher** | 2+ generators ready + 1 slot → order + clip |
| **PlayCard / PlayResolver** | Energy + idempotency |
| **EffectRouter** | Mock targets; assert stat deltas |
| **CardRuntime** (integration) | Snapshot + hand + fake energy |
| **Equipment** (later) | Outputs modifier table only; energy reads it |

---

## 10. UI linkage (current prototype)

- **Hand UI** (`src/client/ui/CardHand/`) should eventually bind to **replicated hand + energy**, not run generator logic. It is **battle-only** (see **§0**); `Main.client` does **not** mount it on normal join.
- **Inventory UI** (`src/client/ui/Inventory/`) is **non-battle** and reads server-authoritative snapshots via `GetInventory` + `InventoryUpdated`. It should not influence combat authority.
- **Drag, hover, adding cards, draw wave, and hand-mutation edge cases:** [Hand-Drag-And-Card-Add.md](Hand-Drag-And-Card-Add.md).
- **Cooldown wheels** mirror **server progress + ready + `readyCompletedAt`** (or simplified fields derived from them).
- **Targeting UX** (outline, tab-cycle, etc.) complements **§12**; prototype may use name/raycast until stable ids exist.
- **Future:** one **battle HUD** orchestrator may mount hand + other combat widgets together; until then, call `CardHand` bootstrap from the code path that enters battle.

---

## 11. Open decisions (fill when implementing)

- [ ] Progress while hand full: **pause mid-wheel** vs **complete to ready** (doc assumes **complete to ready**).
- [ ] After a clipped delivery (`k < N`), does the **same cycle** still count as fully spent, or partial refund — **default: fully spent** (simplest).
- [ ] Exact `f(base, extra)` for each stat line on player and summon sheets.
- [ ] **Encounter scaling mode:** all-matched-enemies active vs **active+reserve** (recommended for readability/perf).

Resolved by spec link (do not reopen without explicit revision):
- Roster carries multiple summons per run but battle uses one **Active** summon at a time.
- Switching uses cost/cooldown and does not create implicit null enemy attacks.
- Owner-bound cards for benched summon are dormant by default.

---

## 12. Targeting: identity, server validation, and UX

**Problem (prototype / v1):** if `BattlePlayCard` carries a target **string** derived from **instance `Name`** or a client **raycast** hit, **duplicate names** make the server unable to distinguish enemies; weak validation is easier to spoof.

**Production upgrade path** — three layers: **stable id**, **server registry + rules**, **client clarity**.

### 12.1 Stable target identity (`MonsterId` / `BattleTargetId`)

- Assign each **valid enemy (or targetable entity) in the encounter** a **unique, opaque id** for the lifetime of that battle (e.g. UUID, monotonic integer per session, or `encounterId .. slotIndex` if slots are authoritative).
- Store it where the server and tools can read it consistently:
  - **Attribute** on the model root (e.g. `MonsterId`), **and/or**
  - **CollectionService tag** + internal map — attribute is usually enough for debugging and replication-adjacent tooling.
- **Client → server:** `BattlePlayCard` sends this **id** (not display name). Names remain cosmetic for UI labels.

### 12.2 Server registry and validation

- On **encounter spawn** (or battle enter), the server builds a **registry** of legal targets: `id → { alive, position ref, team/faction, … }`.
- On each play, **PlayResolver** checks at minimum:
  1. **Id ∈ registry** for this player’s battle session.
  2. **Target still valid** (alive, not banished, phase allows targeting).
  3. **Optional — range:** distance from player (or from designated origin) ≤ card’s `maxRange` (or global battle rule).
  4. **Optional — line of sight:** ray or obstruction check **on the server** if design requires it (prevents wall shots; heavier cost — add when needed).
- **Reject** invalid plays with a **replicated reason** (or event) so the client can show feedback without guessing.

Registry entries are **removed or marked dead** when the enemy dies; ids are not reused mid-fight unless you explicitly design recycle semantics.

### 12.3 Client targeting UX (clutter and mis-picks)

Raycasts through **crowded** scenes often hit the **wrong** part or foreground geo. Server-side ids fix **authority**, not **feel**. Recommended UX (pick what fits your camera and pace):

| Pattern | Role |
|--------|------|
| **Soft highlight / outline** on current **soft target** (enemy under reticle or nearest to ray hit) | Confirms what a drag-release will send |
| **Tab / shoulder buttons** to **cycle** legal targets in a fixed order (e.g. left-to-right by spawn index) | Works when models overlap |
| **Click nameplate** or list row | Precise pick on busy fights |
| **Optional confirm** for high-cost or elite-only cards | Reduces catastrophic misplays |

Replicate or derive **“legal target set”** or **focus index** from the server if you need strict sync; for solo PvE, client cycle + server id check is often enough.

### 12.4 Relationship to [Keypointv1.md](Keypointv1.md)

`Keypointv1.md` keeps the name/string targeting note as historical checkpoint context only.  
For current design and implementation direction, use this section (§12) and [Battle-Targeting-Reorg-Architecture.md](Battle-Targeting-Reorg-Architecture.md) as authoritative.

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-03 | Initial CoreLog doc: sheets, generator, hand clip, ready priority, snapshot, networking notes. |
| 2026-04-03 | Renamed **monster** → **summon** throughout; added **§7 Card runtime (card manager façade)**; file renamed to `Card-Summon-Battle-Core.md`. |
| 2026-04-03 | **§0 Battle-only UI:** hand / energy / deck / battle chrome mount only during battle; clarified snapshot wording vs lobby join; **§10** notes client bootstrap does not auto-mount hand. |
| 2026-04-03 | **§10** link to companion [Hand-Drag-And-Card-Add.md](Hand-Drag-And-Card-Add.md) (drag, hover, card add, dynamic cap notes). |
| 2026-04-04 | **§12 Targeting:** stable `MonsterId` / battle target id, server registry, optional range/LoS, client UX (outline, tab-cycle, nameplate); **§6** / **§10** cross-links. |
| 2026-04-04 | Intro link to [Progression-Loop-And-Battle-Stacks.md](Progression-Loop-And-Battle-Stacks.md) (progression + stacks). |
| 2026-04-06 | **§1–2:** character + pet generators, **§2.2–2.3** starter energy/hand/opening deal; link [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md); **§3.3** multi-generator wording; terminology table tweak. |
| 2026-04-07 | Runtime checkpoint: world-authored target id hint on enter, multi-enemy `enemies[]` snapshots, per-target play validation + per-target damage viz; added open decision for active+reserve encounter scaling. |
| 2026-04-18 | **§2.6 Combat summon unit:** snapshot `summons[]`, server HP + innate regen, ally heal via `summonEntityId`, client `summon` ray; **visuals** on **server** `SummonWorldVisuals` + shared `SummonFollowerLayout` (replicated orbs for all players; ambient + battle). Gaps: party merge, damage to summon, real rig/preload, passives beyond regen. |