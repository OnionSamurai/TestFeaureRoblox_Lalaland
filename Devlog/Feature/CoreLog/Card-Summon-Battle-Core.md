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

**Starter tuning (combat energy regen, summon `handMax` 1–2, deck draw wheel):** [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md).

> [!note] Design pivot (2026-06)
> **Summon-owned deck rotation** replaces **weighted pool rolls** as the default card source. Each summon carries a constructed **deck** (≥20 cards, max **3×** duplicate per `cardDefId`); battle draws sequentially from a shuffled **draw pile**, recycles **discard** when empty, and does **not** reroll the hand on wheel tick. **Mock / v1 code** may still use legacy pool weights and dual generators until migrated — see [Keypointv1.md](Keypointv1.md).

**Targeting (enemy / ally / self / free + summon ally id):** [Battle-Targeting-Reorg-Architecture.md](Battle-Targeting-Reorg-Architecture.md).

**Run roster + active summon switching rules (authoritative v1):** [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md).

**Battle HP bars (player vs summon HUD + design canvas):** [Battle-HP-Bar-UI.md](Battle-HP-Bar-UI.md).

---

## 0. Scope: battle-only UI (not lobby / default join)

**Card hand, energy, plays/HP chrome, deck limit, and related battle HUD do not exist outside an active battle.** When a player joins the experience in the normal (non-battle) flow, they should **not** see that layer: no hand strip, no energy orb, no deck book, no battle HP/plays readout tied to this system.

- **Mount** battle chrome when the **battle session** starts (server signals or shared state flip to “in combat”).
- **Unmount** (or hide) when the battle ends and the player returns to exploration, hub, or other non-battle modes.
- **Replication / snapshots** elsewhere in this doc (hand list, energy, deck snapshot + draw piles, `seq`) apply to **battle lifecycle** — e.g. loading into an encounter, mid-fight reconnect, or resume — **not** to “first spawn in the world” unless that spawn is already inside a battle instance.

The client bootstrap should **not** start the card-hand React root on generic `PlayerGui` init; a **battle entry** module (or equivalent) owns `require(.../bootstrap/CardHand).start()` and the matching teardown.

**Update (2026-04-08):** Inventory UI is **non-battle** and is allowed to mount in default join. It uses a small bottom-right **Bag** button; it auto-hides during battle.

**Dev test (mocktest):** `src/client_mocktest/battle/BattleModeHarnessMocktest.client.luau` — tags **`battleradius`** / **`battle`** (enter → `CardHand.start`) and **`battleE`** (exit → `CardHand.stop()`). Gated by `Mocktest_BattleModeHarness`; omitted from `production.project.json`.

---

## 1. Terminology

| Term | Meaning |
|------|--------|
| **Card definition** | Static data: id, cost, type (Strike / Guard / Tactic), effect hooks, element tags, etc. |
| **Card instance** | Runtime object in hand or piles (definition + optional battle modifiers). |
| **Deck (loadout)** | **Saved** list per summon (profile): **≥20** entries, **≤3×** the same `cardDefId`. Edited **outside battle** only. |
| **Draw pile** | Runtime shuffled stack drawn during battle (copy of deck after shuffle). |
| **Discard pile** | Played or benched-from-hand cards this fight; recycled when draw pile is empty. |
| **Hand** | Active summon’s held card instances; capped by that summon’s **`handMax`**. |
| **Generator / wheel** | Cooldown cycle on the **Active summon** → on complete, **draw** from draw pile into hand (no weighted roll). |
| **Summon (pet)** | Combat identity: owns deck, `handMax`, wheel cadence, and signature stacks. |
| **Combat energy** | **Player** resource in battle; regens on a timer; spent to **play** cards. |
| **Exploration energy** | **Separate data model** out of battle (roster / node travel); not spent on card play. See [Battle-HP-Bar-UI.md](Battle-HP-Bar-UI.md). |

**Deprecated as default:** `{ cardId, weight }` **pool rolls** and a second **character pool** generator. Legacy docs and mocks may reference them until code migrates.

---

## 2. Player sheet vs summon sheet (base + extra)

### 2.1 Shared pattern

| Layer | Scope | Examples |
|--------|--------|----------|
| **Base (permanent)** | Profile / save / innate growth | Default max energy, default regen interval, innate type boosts |
| **Extra (battle)** | Cleared end of battle | Temp buffs, fight-only haste, debuffs |

**Battle-effective value:** document one function per stat, e.g. `effective = f(base, extra)` (start additive; add multipliers later). All systems read **effective** values during battle, not scattered formulas.

### 2.2 Player battle sheet (minimal v1)

- **Combat energy:** `maxEnergy`, `currentEnergy`, **regen interval** — starter default **+1 energy every 2 s**, `maxEnergy = 10`, battle enter `currentEnergy = 0` (tunable per [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md)). **Regens only during active battle.**
- **Exploration energy:** **not** on this sheet — separate roster / profile fields; full between fights for HUD mirror only.
- **Type boosts:** **atk**, **defend**, **buff** — flat modifiers for card resolution (start at 0).
- **Cooldown modifiers:** affect energy regen (and later, per-type cooldowns if split).

**Hand is not on the player sheet** — see §2.3 summon deck runtime.

### 2.3 Summon deck loadout (persistent)

- **Deck list:** per summon id on profile — **minimum 20** card slots, **maximum 3** copies of any single `cardDefId`.
- **Edited outside battle** (deck book / summon loadout UI). Battle consumes a **snapshot**; no mid-fight deck edits.
- **Default decks:** each summon ships a curated **starter 20** (authored content, not generic filler).
- **Meta progression:** unlock extra slots, replace filler with signature ids, evolve card rules — not “shift pool weights.”

### 2.4 Battle opening (encounter start)

- **Active summon** deck is copied → **shuffled once** → becomes **draw pile**; discard empty; hand empty unless a mutator pre-deals.
- **Opening draw (optional):** server may deal up to **`handMax`** from draw pile immediately for immediate agency (product choice — default **yes** for starter summons).
- **Generator wheel** begins at **progress 0** / not armed unless a mutator says otherwise.

### 2.5 Summon profile (persistent)

- **Innate:** identity, baseline wheel stats, **`handMax`** (summon attribute: **1** = singles rhythm, **2** = pair rhythm), flavor.
- **Card list:** deck loadout (§2.3); upgrades / evolutions **mostly outside battle**.
- **Meta progression:** unlock ids, deck slots, permanent upgrade tiers (save-backed).

### 2.6 Summon deck runtime (battle session, per roster slot)

Each summon on the roster maintains **its own** piles while benched or active:

| Field | Role |
|-------|------|
| **`drawPile`** | Ordered stack of card instances remaining to draw (pop from top). |
| **`discardPile`** | Instances already played or returned from hand on bench. |
| **`hand`** | Instances currently held when this summon is **Active** (cap = `handMax`). |

**Wheel / generator stats:** cycle duration, **`cardsPerCycle`** (default **= `handMax`**: draw 1 or 2 per ready tick, clipped by empty slots).

**Sync/UI:** normalized wheel progress, **ready** state, **`readyCompletedAt`**, pile counts (optional), hand `seq`.

### 2.7 Combat summon unit — what exists vs not yet (2026-04-18)

This subsection tracks **authoritative battle summons** (HP, ally heals, snapshot) separately from **deck / wheel “summon”** (§2.6). Cross-link: **[Battle-Targeting-Reorg-Architecture.md](Battle-Targeting-Reorg-Architecture.md)** — `summonEntityId` ally payloads and client ray rules.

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
| **Deck draw / rotation** | Target design (§2.3–§4): per-summon draw/discard piles, shuffle-on-activate, recycle discard — **mock still uses weighted pools** ([Keypointv1.md](Keypointv1.md)). |

---

## 3. Hand capacity and draw delivery (overflow)

**Scope:** **Active summon only** — one wheel draws from that summon’s **draw pile**. No second character-pool generator in this design.

### 3.1 Hand cap clips delivery (no leftover queue)

When a cycle would draw **N** cards (`cardsPerCycle`, usually = `handMax`) and only **S** slots are empty:

- Deliver **`k = min(N, S)`** cards only (pop from **draw pile**; if draw pile empty, **recycle** per §4 first).
- The remaining **`N - k`** from that **same delivery** are **not stored** — no queue, no banked second card from that tick.

**Example:** `handMax = 2`, hand has **1** free slot; cycle completes → player receives **1** card; the second draw from that tick is **skipped** for that cycle.

### 3.2 No hand reroll on wheel tick

**Rejected default:** return all hand cards to deck, shuffle, redraw (roguelike reroll). Depth comes from **deck order**, **switch**, and **stacks** — not from erasing hand planning each tick.

Optional future: a rare **Tactic** card may shuffle subsets — must be explicit card text, not generator behavior.

### 3.3 Cooldown wheel and “banked readiness” (cycle complete, hand full)

Separate **progress** from **delivery**:

1. **Progress** fills over the cycle (e.g. 2s) — UI wheel.
2. While **hand has room** and the cycle completes: **draw** from draw pile (§4), apply **clip rule** above, then reset/restart cycle per product rules.
3. While **hand is full**: allow completion → **ready** flag + timestamp **`readyCompletedAt`**; **no cards** enter hand until `emptySlots > 0`. On space, run **delivery** with clip rule, then clear ready and restart cycle.

Cards **remain in hand** until played (no automatic stale / rot timer in v1).

### 3.4 Summon switch — deck state (see also [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md))

When switching Active summon **A → B**:

1. Pay **switch cost** (intentionally **high**) + respect cooldown.
2. **A:** any cards in **hand** move to **A’s discard pile**; A benched with **A’s draw/discard piles unchanged** (no shuffle).
3. **B:** becomes Active; **B’s** existing draw/discard/hand state resumes; **no shuffle** unless B’s draw pile is empty and **recycle** (§4) runs.

Switch reads as **“change to another deck line”**, not a free reroll.

---

## 4. Deck draw, shuffle, and recycle (replaces weighted pools)

### 4.1 Initial shuffle

- On **first activation** of a summon in this battle (enter or first time it becomes Active): copy deck snapshot → **shuffle once** → **draw pile**; **discard** empty.

### 4.2 Draw on wheel delivery

- Pop up to **`min(cardsPerCycle, emptySlots, drawPile.length)`** instances from draw pile into hand.
- If **draw pile is empty** before a pop: run **recycle** (§4.3), then continue the same delivery if possible.

### 4.3 Recycle when draw pile is empty

When **draw pile** is empty and **discard** has cards:

1. **Shuffle discard** → becomes new **draw pile**.
2. Clear **discard**.
3. Continue drawing if the wheel delivery still owes cards.

**Not used:** strict “second pass in fixed discard order without shuffle.” Long fights may loop the deck multiple times.

### 4.4 Play → discard

- On successful play: remove instance from **hand** → push to **discard** (after effect resolves).
- **Draw pile and discard both empty** and hand empty: wheel may tick **ready** but delivers **nothing** until a mechanic returns cards (v1: should not occur if recycle works).

### 4.5 Determinism and tests

- **Server-only** pile mutations; replicate hand + optional pile counts / top-of-deck preview policy.
- **Tests:** fixed shuffle seed → expect exact draw sequence across recycle boundary.

---

## 5. Deck snapshot (single source of truth per battle)

At **battle start** (and when a summon **first activates** if lazy-init), server builds from profile + unlocks:

- Ordered **deck definition** (expanded instances or id+count expanded then shuffled).
- **`handMax`**, **`cardsPerCycle`**, wheel duration from `f(base_summon, extra_summon)`.

**Why:** anti-cheat (“client can’t play an id not in snapshot”); tests; reconnect resumes **draw/discard/hand** state per summon slot.

Mid-fight deck definition changes are **optional** only if you **bump deck revision** and replicate it (defer v1).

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

- **Materialize:** wheel draw → pop from **draw pile** (recycle if needed) → validate against **deck snapshot** → create/move **card instance** → hand pipeline (`HandService` add with clip rules).
- **Play pipeline:** validate energy + hand membership + targets → spend energy → remove instance → **route effect** to player stats, **friendly summons**, or **enemies** as defined by the card.
- **Single rules surface:** snapshot checks, instance ids, deduplication hooks for networking.

### 7.2 Split to avoid a god-object

| Piece | Role |
|--------|------|
| **CardCatalog / definitions** | Static: id → cost, type, effect key |
| **CardFactory** | `createInstance(defId, modifiers)` |
| **HandService** | Add/remove, `min(N,S)` clip |
| **PlayResolver** | Validate + spend + call effect dispatcher |
| **EffectRouter / handlers** | Per effect: mutate player sheet, summon sheet, enemy HP, etc. |

Callers (battle tick, remotes) use one **`CardRuntime`** (or `CardManager`) module that **composes** the above; it should **not** own energy regen math, summon cooldown stepping, or enemy AI — those stay separate services it **invokes**.

### 7.3 Data flow (draw → hand → play)

1. **Wheel completes** → pop instance(s) from **Active summon draw pile** (recycle discard if empty).
2. **CardRuntime** validates id ∈ deck snapshot, places instance in **HandService**.
3. Player requests play → spend **combat energy** → instance to **discard** → **PlayResolver** → **EffectRouter** applies to the correct **faction** (self / summon / enemy).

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
| **Deck draw / recycle** | Fixed shuffle seed → known draw order through recycle |
| **Loot rolls (items)** | Multi-roll weights + `"none"` outcomes; fixed RNG → known sequences |
| **Inventory merge** | `ItemStash[itemId] += count` behavior; category filtering is view-only |
| **Summon wheel** | Cycle completion, ready timestamps, delivery when slots open |
| **Summon switch** | Bench hand → discard; resume benched piles without shuffle |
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

- [ ] Opening deal: **full to `handMax`** vs **empty hand** at enter (doc default: **full** for starter).
- [ ] After a clipped delivery (`k < N`), does the **same cycle** still count as fully spent — **default: fully spent** (simplest).
- [ ] Exact `f(base, extra)` for each stat line on player and summon sheets.
- [ ] **Encounter scaling mode:** all-matched-enemies active vs **active+reserve** (recommended for readability/perf).
- [ ] Deck editor UX: warn on **3× high-cost clumps** possible after shuffle (content tooling).
- [ ] **Legacy mock migration:** retire weighted pool + dual generator when deck draw lands in `BattleSession`.

Resolved by spec (do not reopen without explicit revision):

- **Summon-owned deck** (≥20, ≤3 dup), **shuffle on activate**, **recycle discard with shuffle**.
- **No hand reroll** on wheel tick.
- **`handMax` / `cardsPerCycle`** are **summon attributes** (typical **1** or **2**).
- **Combat energy** regens in fight; **exploration energy** is a separate model.
- Roster carries multiple summons; one **Active** at a time; switch cost **high** + cooldown.
- Switch: bench hand → that summon’s **discard**; resume benched **draw/discard** without shuffle.
- Owner-bound / dormant card rules apply only if **neutral** (non-summon) cards exist later — default kit is **Active summon deck only**.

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
| 2026-06-19 | **Deck rotation pivot:** summon-owned deck (≥20, ≤3 dup), draw pile / discard recycle, per-summon `handMax`, single Active wheel, combat vs exploration energy split; **replaces** weighted pool default (see top callout). |