---
title: "CoreLog — Simple progression loop, permanent upgrades, and stack combat"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
packages: []
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!note]- This note
> **Why:** Meta progression — deps = **`game/battle`** stack in map.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# CoreLog — Simple progression loop, permanent upgrades, and stack combat

**Purpose:** Lock a **player-simple** product frame: **get summons → upgrade them → unlock or earn the next → fight harder enemies**. This doc expands **permanent upgrade** lanes and folds in a **stack-based battle layer** so Strike / Guard / Tactic cards have depth beyond flat numbers without exploding system count.

**Aligns with:** [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) (deck draw, hand clip, deck snapshot, targeting §12), [Keypointv1.md](Keypointv1.md) (battle mock scope).

**Audience:** design + engineering (data shapes can follow later; intent first).

---

## 1. Player fantasy in one paragraph

The player **collects summons**—each summon is a **combat identity** with its own **constructed deck** (≥20 cards) and, when **Active**, a **wheel** that draws from that deck in shuffled order. They **upgrade** favorite summons (hand rhythm, wheel speed, deck slots, signature potency). They **unlock or craft** new summons to answer **new enemy rules**. **Harder enemies** and **epic bosses** sit at the top of a **content ladder** that rewards both **raw power** and **the right tool**. Combat stays **real-time**: **combat energy** (player, regens in fight), summon **hand cap** (1–2), **draw pile / discard recycle**, and **meaningful target/stack decisions** in the moment.

**Starter pacing:** [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md).

---

## 2. The core loop (non-negotiable simplicity)

```mermaid
flowchart LR
  A[Earn materials / currency] --> B[Upgrade owned summons]
  A --> C[Unlock new summon]
  B --> D[Fight harder tier]
  C --> D
  D --> A
```

**What we optimize for**

| Player question | Answer in the game |
|-----------------|--------------------|
| What am I grinding for? | **This summon** feels better **or** I unlock **that** summon. |
| Why fight harder stuff? | **Better drops** + **gates** to the next region / epic boss. |
| What makes combat deep? | **Stacks** on enemies (and optionally player), **phases**, **deck order + switch + hand cap + combat energy**—not twelve passive skill trees. |

**What we defer or keep minimal**

- Account-wide “+10% all damage” forests (thin, capped if present).
- Many card **types** beyond **Strike / Guard / Tactic** until identity is stable.
- Permanent power hidden inside **temporary** systems (see §5).

---

## 3. Permanent upgrades — three pillars

Permanent progression is **save-backed**. It should change **reliability and identity**, not introduce a new verb every tier.

### 3.1 Pillar A — Roster (get summons)

**Goal:** “I got a **new** toy; the puzzle space widens.”

| Source | Role |
|--------|------|
| Story / region gate | Guarantees access to a **role** (e.g. shield strip, cleanse). |
| Boss / epic drop | Prestige summon shard, **signature** unlock, or **ultimate** tier material. |
| Shop rotation + craft | **Spice** and **sink**; not the only path to core identity (see §3.4). |
| Duplicate → conversion | Duplicates fund **affinity** or **signature tier** on *that* summon—avoids dead pulls. |

**Design check:** the player should **name** the new summon’s job in one short phrase (“my shield breaker,” “my sustain”).

---

### 3.2 Pillar B — Per-summon power (upgrade summons)

**Goal:** “**This** summon is **more itself**—I feel it on the wheel and in the hand.”

All tracks below are **scoped to one summon id** (or summon instance in save). Prefer **milestones** (I → II → III) then **sideways** unlock (cosmetic, title) or **cap**—avoid infinite +1% ladders.

#### Track 1 — Generator (rhythm)

| Upgrade | Player feel | Notes |
|---------|-------------|--------|
| **Cycle time** | “Comes back faster.” | Strong; use **floor** cap. |
| **Cards per cycle** | “Bigger moments.” | Watch **hand cap** and `min(N,S)` clip (Core §3). |

Replicated in battle as **effective** generator stats on the **summon battle sheet** (Core §2.4).

#### Track 2 — Deck / loadout (“truer kit”)

| Upgrade | Player feel | Notes |
|---------|-------------|--------|
| **Extra deck slots** | “My list is less filler.” | Unlock slots **21+** or replace generic ids with signature |
| **Signature unlock** | “I added **my** card to the rotation.” | Add id to editable deck (respect ≤3 dup cap) |
| **Remove / banish filler** | “Less dead draws.” | Curated defaults + player edits outside battle |

Deck at battle start = **snapshot** (Core §5); mid-fight deck revision is optional and must bump **revision** if replicated.

> **Deprecated track:** “shift **pool weights** toward signature” — replaced by **deck editing** and slot unlocks (2026-06).

#### Track 3 — Signature card potency (numbers + small hooks)

| Upgrade | Player feel | Notes |
|---------|-------------|--------|
| **Signature damage / mitigation** | “Same card, hits harder.” | Apply only to `Signature` cards to protect identity. |
| **Card evolution** | “Same name, **clearer** job.” | Small rule delta (e.g. apply stack → apply stack + splash), not only +5 dmg. |

#### Track 4 — Ultimate (sweet spot)

| Upgrade | Player feel | Notes |
|---------|-------------|--------|
| **Potency / boss utility** | “I **break** this phase.” | Strip shield layer, interrupt add spawn, etc.—**boss-shaped**. |
| **Frequency rule** | “I **count** on it once per fight.” | Tune once/fight vs meter; align with cutscene policy (short repeat, skippable). |

---

### 3.3 Pillar C — Account (light touch)

**Goal:** QoL and **thin** global baseline so summons stay the star.

Examples (all **softly capped**):

- +1 **max energy** after major milestones.
- Slight **regen** improvement.
- Optional **type boost** (Strike / Guard / Tactic) as **small** flat modifiers (Core §2.2)—do not let this dwarf summon investment.

**Rule:** if an account upgrade is **more exciting** than unlocking a new summon, the balance is wrong for this product.

---

### 3.4 Shop rotation + craft (how they fit without breaking simplicity)

| System | Primary job |
|--------|-------------|
| **Rotating shop** | Urgency, **variants**, discounts, **material bundles**, rare **cosmetics**—*excitement*. |
| **Craft / fixed track** | Predictable **signature / cycle / affinity**—*agency*. |
| **Boss-tagged drops** | **Ultimate** and **signature evolution**—*saga* tied to epic gates. |

**Anti-frustration:** pity, buckets (“one offer per role”), or **craft any** at higher material cost so players are never **hard-blocked** from progressing **one** favorite summon for weeks.

---

## 4. Temporary battle layer (this fight only)

**Definition:** anything in **`extra`** on player or summon sheets, plus **encounter mutators**, plus **in-fight state** that **resets** when the battle ends (or when a phase explicitly clears it).

**Pattern from Core:** `effective = f(base, extra)` for stats that should merge permanent + temporary (Core §2.1).

Examples:

- Start-of-fight boon: +energy early, −damage taken for N seconds.
- Enemy-applied debuff: slower regen until cleansed by a **Tactic** card.
- Mutator on the node: “+enemy damage, +rare material drop.”

**Rule:** **no** economy progression required from `extra`; temporary layers are **feel** and **puzzle**, not the main grind spine.

---

## 5. Stack battle system (depth without new card types)

**Problem solved:** Strikes are not “plain 30”—they **change fight state** that the player can **see** and **plan around**.

### 5.1 What a “stack” is

A **stack** is a **named counter** (or charge) attached to an **entity** for the duration of the fight (or phase), with **clear rules** for **apply**, **cap**, **decay**, and **consume**.

**Entities (v1 recommendation)**

| Entity | Examples of stacks |
|--------|-------------------|
| **Enemy** (per target id) | Vulnerable, Burn, Armor, Marked, Boss phase meter |
| **Player** (optional) | Bracing, Charge (next Strike bonus), Overheat |
| **Global encounter** (optional) | Timer pressure, “enrage” counter |

**Authority:** server owns stack values; client displays icons + numbers from **snapshot** or **event deltas** (implementation choice—see §8).

---

### 5.2 Stack families (design, not final schema)

Use **few** global stack **archetypes** so UI and tuning stay sane. Summon **identity** is which archetypes its cards **apply / amplify / consume**, not a unique stack type per card.

| Archetype | Typical behavior | Player read |
|-----------|------------------|-------------|
| **DoT / periodic** | Tick damage or pressure each beat; cap stacks | “I need time or more Strikes to pay off.” |
| **Vulnerable / Marked** | Next hit(s) deal bonus or trigger consume | “Set up → cash in.” |
| **Armor / shield segment** | Absorbs damage or must be **stripped** by a rule | “Boss puzzle—wrong loadout tanks.” |
| **Slow / control** | Delays enemy action or telegraph | “I bought breathing room.” |
| **Player charge** | Next Guard/Strike stronger; consumed on play | “I’m holding a swing.” |

**Summon signature:** e.g. Fire summon **applies Burn** and has cards that **detonate** Burn; Ice summon **slows** and **shatters** at threshold. Same **archetypes**, different **kits**.

---

### 5.3 Card hooks (how Strike / Guard / Tactic use stacks)

Each card definition can reference **at most two** primary hooks (keeps real-time readable):

1. **Apply** — add stacks to enemy or self.  
2. **Consume** — if target has stack ≥ N, extra effect and reduce stacks.  
3. **Require** — only playable if condition (optional; use sparingly).  
4. **Shape** — single / splash / lowest-HP (targeting depth without new types).

**Guard** cards typically **clear** a player debuff, **grant ward** (can be modeled as stacks on player), or **reduce** incoming hit via **Armor** on player.

**Tactic** cards **draw**, **accelerate a wheel**, **apply Marked**, or **trade** resources for **Charge**.

---

### 5.4 Caps, decay, and phase clears

| Rule | Why |
|------|-----|
| **Per-stack cap** | Prevents infinite scaling and UI overflow. |
| **Decay at end of round / every N seconds** | Keeps pressure to **re-apply**; rewards rhythm. |
| **Boss phase transition** | Clear or halve selected stacks—**pacing** and readability. |

Document each stack id in data: `maxStacks`, `decayRule`, `consumeOnHit`, `immuneTags` (boss resistances).

---

### 5.5 Boss / epic encounters

**Epic monsters** should test **composition** (which **summon pet** + character loadout / which **tools** you brought) **and** **one readable mechanic**:

- Shield phase → need **strip** or **consume Armor** pattern.  
- Add phase → need **splash** or **priority** rules.  
- DPS check window → need **Charge** or **Vulnerable** setup.

**Permanent upgrades** then feel purposeful: “I **unlocked** the strip summon” or “I **evolved** my Mark applier” beats “I have +200% generic damage.”

---

### 5.6 UI / UX (minimum viable clarity)

- **Enemy nameplate** or **world bar**: top 2–3 stack icons + count.  
- **Telegraph** when a consume or phase check is about to happen (color flash, sound).  
- **First-time** tooltip for each new stack id in a region; then rely on icons.

---

## 6. How permanent upgrades and stacks work together

| Permanent track | Stack interaction (examples) |
|-----------------|------------------------------|
| **Signature potency** | +damage on cards that **apply** or **consume** a specific stack id. |
| **Affinity** | More rolls of cards that **apply** the summon’s signature stack. |
| **Ultimate** | Mass **apply**, **strip**, or **consume all** of an archetype once per fight. |
| **Card evolution** | Apply 1 stack → apply 2; consume → also **splash**; etc. |

**Avoid:** a global permanent “all DoTs +50%” unless you want every summon to feel samey.

---

## 7. Content ladder and gates (fight harder enemies)

**Tier structure (conceptual)**

| Tier | Enemy profile | Player expectation |
|------|---------------|-------------------|
| **Story / normal** | Teaches stacks and one summon rhythm | Clear with starter trio |
| **Elite** | One mutator + higher stats | Upgrade **one** track or small roster add |
| **Epic / legendary** | Phase mechanics + composition check | New summon **or** signature evolution **or** ultimate tier |

**Gates (keep readable)**

- **Soft gate:** node is hard without role X; still **attemptable**.  
- **Hard gate:** region requires **quest summon** or **key item**—use sparingly.

**Rewards scale** with tier: higher **material tier**, **shards** for specific summon families, **cosmetics** for epic clears.

---

## 8. Implementation notes (engineering)

**Permanent data (save)**

- Per summon: `cycleTier`, deck slot unlocks, `signatureCardTiers` map, `ultimateTier`, saved **deck list** (≥20, ≤3 dup).  
- Account: combat energy / regen modifiers, exploration energy fields, unlocked summons list.

**Battle session (server)**

- On enter / first activate: build **deck snapshot** + shuffle → **draw pile**; per-slot **discard** + **hand**; **effective wheel stats** from `f(base_summon, extra_summon)` and account base.  
- **Stacks:** map `(entityKey, stackId) → count` + replication strategy:
  - **Snapshot subset** each tick (simple, more bandwidth), or  
  - **Events** on change (efficient, needs ordering with `seq` discipline).

**Play resolution**

- Card effect runs on server: validate target id (Core §12), mutate stacks, HP, energy, hand.  
- Client animates from **authorized** result.

**Testing**

- Fixed **battle seed** + stack assertions per encounter id.  
- Regression: cap/decay/consume rules per stack id table.

---

## 9. Design checklist (before shipping breadth)

- [ ] Player can state the loop in **one sentence** without mentioning shop RNG.  
- [ ] Each summon has **one signature stack hook** (or clear non-stack identity).  
- [ ] No more than **~6** distinct stack **icons** on screen at once for a single target.  
- [ ] Every permanent tier has a **visible** change (wheel, card frame, tooltip line, ultimate).  
- [ ] Epic fight **fails forward** with material or knowledge, not only frustration.  
- [ ] Rotation shop never the **only** source of **core** signature progression.

---

## 10. Companion docs

- [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) — deck draw, hand clip, deck snapshot, base/extra, targeting.  
- [Battle-Starter-Tuning.md](Battle-Starter-Tuning.md) — default energy, hand, opening deal.  
- [Keypointv1.md](Keypointv1.md) — v1 mock scope and code map.  
- [Hand-Drag-And-Card-Add.md](Hand-Drag-And-Card-Add.md) — drag and hand mutations (if present).

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-04 | Initial doc: simple loop, permanent pillars (roster / per-summon / account), temp layer, stack combat, boss integration, implementation notes. |
| 2026-04-06 | Dual-generator / character + pet wording; link **Battle-Starter-Tuning**; epic composition wording. |
| 2026-06-19 | Pool/affinity track → **deck/loadout** upgrades; align fantasy + implementation notes with deck rotation pivot. |
