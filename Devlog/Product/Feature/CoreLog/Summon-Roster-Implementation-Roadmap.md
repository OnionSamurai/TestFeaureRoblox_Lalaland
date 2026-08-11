---
title: "Summon Roster Implementation Roadmap (3 Summons + Switching + Sync)"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/summon
  - game/battle
packages:
  - janitor
  - react
  - reactroblox
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Summon switch / visuals.

> [!abstract]- react
> **Why:** Roster UI.

> [!abstract]- reactroblox
> **Why:** Roster mount.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Summon Roster Implementation Roadmap (3 Summons + Switching + Sync)

Purpose: a long-horizon implementation plan to ship 3-summon battle switching first, then synchronize summon/card/skill behavior with profile inventory safely.

Related specs:
- [Summon-Roster-Switching-Rules.md](Summon-Roster-Switching-Rules.md) (authoritative battle rules)
- [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) (core battle architecture)
- [Battle-Targeting-Reorg-Architecture.md](Battle-Targeting-Reorg-Architecture.md) (targeting authority and payloads)

---

## 0) Product boundaries (lock before coding)

Non-negotiable v1 boundaries:
- Player carries up to 3 summons in run roster.
- Only 1 summon is Active during battle.
- Bench summons are not normal enemy targets.
- Switching uses cost + cooldown.
- Owner-bound cards on benched summon become dormant by default.
- Enemy attacks use cast-lock with redirect; no null-by-default attack outcomes.

If a change proposal breaks any boundary above, update the rules doc first and align all related docs before implementation.

---

## 0.5) Current progress (living — adjust as you ship)

**Done (recent):**

| Area | What shipped |
|------|----------------|
| **Battle roster + switch** | `BattleSession`: 3 summons, `trySwitchSummon`, energy cost, bench IDs, snapshot `summonRoster` (incl. cooldown remaining + cost). |
| **Global switch cooldown** | `SummonSwitchCooldown.luau`: one **6s** gate on `GetServerTimeNow()` for **both** overworld profile switch and battle switch; `BattleNetwork` enforces before `trySwitchSummon`; snapshot `switchCooldownRemaining` from `remainingSec(session.player)`. Removed duplicate `switchCooldownEndsAt` on session + removed **battle switch** use of `lastPlayAt` / `PLAY_COOLDOWN` (card play still throttled separately). |
| **World companion orb (battle + OOB)** | `SummonWorldVisuals` + client `SummonVisualSmoother`: stable orb, attrs swap; battle row via `summonById`; **Luau fix:** `provider` declared **before** `findSessionForPlayer` so session resolution is not a nil-global trap. |
| **Visual assets** | `default.project.json` / `production.project.json`: `ReplicatedStorage.Assets.Summons.Base` placeholder `SummonA`/`B`/`C` models; defs use optional `worldVisualAsset`. |
| **Mocktest** | `SummonSwitchMocktest`: OOB **J** cycle starts at roster **[1]** (`oobCycleIndex = 0`) to avoid first-press no-op vs saved ice profile; `Feature/Mocktest/Featurelist.md` kept in sync. |

**Known gaps / tech debt (next slices):**

| Gap | Notes |
|-----|--------|
| **Mock card defs** | Server logs: `skipped unknown card def "mock_spark"` etc. — align `summon_*` `poolCardIds` with real `Card` defs or add mock defs to catalog for clean pet-gen / switch redraw. |
| **Roadmap field names** | Snapshot uses `rosterSummonDefIds`, `activeSummonEntityId`, `benchSummonEntityIds` (not the older `*Ids` names in §1.1 below) — treat table as conceptual match. |
| **Switch cooldown field** | Prefer doc term **global summon switch cooldown** (`SummonSwitchCooldown`); do not reintroduce per-session `switchCooldownEndsAt` without reconciling snapshot. |
| **Phase 1.3–1.5** | Dormant owner cards, generator pause/swap hardening, enemy cast-lock redirect — largely **not** verified against the test matrix yet. |
| **Phase 2** | Profile-owned roster, loadout assembler, mid-session legality — still **after** Phase 1 stability. |

**Optional extras (nice next):**

- Pass `session` into `syncCompanionVisualNow` from `BattleNetwork` on switch (belt-and-suspenders; provider order fix already makes find-session reliable).
- Client HUD line for **overworld** switch cooldown (today snapshot-driven cooldown is battle-centric; global cooldown still applies OOB server-side).
- Orb trace / `DebugSummonWorldVisual` workflow in CoreLog “how to debug” one-pager.

---

## 1) Phase 1 — Battle-only implementation (no profile sync yet)

Goal: make 3-summon roster and switching fully stable inside battle runtime.

### 1.1 Runtime state contract

Add/confirm runtime fields (names as implemented today):
- `rosterSummonDefIds` (max 3 def ids)
- `activeSummonEntityId` (runtime `sum_…` in battle)
- `benchSummonEntityIds`
- `switchCooldownRemaining` / `switchEnergyCost` on **battle snapshot** (`summonRoster`); cooldown source of truth: **`SummonSwitchCooldown`** (global per player, not a field on `BattleSession`)
- summon generator runtime bound to current active summon (`PET_GENERATOR_ID` / `refreshPetGeneratorFromActiveSummon`)

Acceptance:
- Server can answer "who is active now?" at any tick.
- Client receives enough state to render active/bench/switch cooldown (battle path via snapshot; OOB still server-authoritative on switch).

### 1.2 Switch flow (server-authoritative)

Switch request lifecycle:
1. Validate requester in battle session.
2. Validate target summon is in roster and switch-eligible.
3. Validate **global** summon switch cooldown (`SummonSwitchCooldown.canSwitchNow`) and **session** energy (`switchEnergyCost`).
4. Commit active -> bench and bench -> active transition (`trySwitchSummon`); on success call **`SummonSwitchCooldown.noteSuccessfulSwitch`** (same module used for overworld def switch).
5. Trigger dependent updates (cards, generators, targeting state, snapshot push) + **companion orb** (`SummonWorldVisuals.syncCompanionVisualNow`).

Acceptance:
- Switch spam cannot bypass cooldown (global 6s + energy rules).
- Invalid switch requests do not mutate state.
- Overworld and battle switches share one cooldown bucket (no separate inside/outside timers).

### 1.3 Card ownership and dormancy

Card instance contract:
- optional `ownerSummonId`
- optional `isDormant`

Rules:
- outgoing summon owner cards become dormant on bench.
- dormant owner cards become active when owner returns to Active slot.
- server play validation rejects dormant owner card usage.

Acceptance:
- No playable benched-owner card leakage.
- Hand state remains deterministic across repeated switches.

### 1.4 Generator behavior under switching

Rules:
- Active summon generator runs.
- Bench summon generators paused (or not stepped).
- On switch, generator context swaps cleanly without duplicate deliveries.

Acceptance:
- No double-generation race during rapid switch windows.
- Hand generation remains consistent with server ordering policy.

### 1.5 Enemy cast-lock + redirect integration

Rules:
- target lock at cast start.
- if invalid at resolution: active summon -> player -> explicit-skill miss only.

Acceptance:
- switching cannot cause accidental null attacks by default.
- redirection reasons can be debugged from server logs/events.

### 1.6 Battle snapshot and UI

Snapshot should expose:
- active summon identity
- roster/bench identities
- switch cooldown remaining
- dormant card flags (or derivation fields)

UI requirements:
- clear active vs bench indicators
- switch cost/cooldown feedback
- dormant card affordance (grey/lock + reason text)

Acceptance:
- player can understand why a card is unplayable.
- player can understand why switching is blocked.

### 1.7 Phase 1 test matrix (must pass)

- Switch during enemy cast windup.
- Switch with outgoing owner cards in hand.
- Rapid switch spam under cooldown.
- Active summon downed then fallback behavior.
- Reconnect/rejoin mid-battle with correct active/bench/dormant state.

---

## 2) Phase 2 — Profile/Inventory synchronization

Goal: server assembles legal battle roster/cards/skills from persistent profile and keeps battle authority consistent.

### 2.1 Profile schema (persistent)

Minimum persistent fields:
- `ownedSummonIds`
- `summonProgressById` (tier/level/unlocks)
- card ownership/unlock references (direct or summon-derived)
- `battleSummonLoadout` (selected up to 3)
- skill ownership/unlock references

Acceptance:
- profile can fully reconstruct legal battle loadout without client trust.

### 2.2 Battle loadout assembler service

At battle start:
1. Read profile.
2. Validate selected summons are owned/usable.
3. Build legal card pools for chosen summons.
4. Build legal skill list.
5. Emit immutable battle loadout snapshot for session runtime.

Acceptance:
- out-of-profile summon/card/skill cannot enter session.
- loadout assembly is deterministic and testable.

### 2.3 Runtime legality gates

Server checks on every action:
- switch target summon exists in assembled roster.
- played card belongs to legal in-session instance.
- cast skill belongs to legal in-session skill set.

Acceptance:
- client payload remains intent-only.
- tampered payload rejected safely.

### 2.4 Sync policy and revisioning

Recommended policy:
- lock loadout per battle session (revision captured on enter).
- inventory/profile changes outside battle apply next session unless explicit in-battle sync rule exists.

Acceptance:
- no mid-session desync from external inventory mutations.

### 2.5 Phase 2 test matrix (must pass)

- Enter battle with invalid stale loadout id from client.
- Remove ownership in profile and verify server rejection.
- Profile update outside battle does not mutate current session authority.
- Session end then re-enter reflects latest profile state.

---

## 3) Suggested module/service split

Create or formalize these seams:
- `BattleSummonRosterService` (active/bench/switch)
- `BattleCardOwnershipService` (owner/dormant/playability checks)
- `BattleSwitchPolicy` (cost/cooldown/eligibility)
- `BattleLoadoutAssembler` (profile -> battle legal set)
- `BattleSkillEligibilityService` (skill legality from assembled loadout)

Benefits:
- isolates complexity,
- improves testability,
- prevents one giant battle session module.

---

## 4) Milestone sequence (recommended)

1. ~~Runtime contract and snapshot fields~~ — **largely done** (tune names in docs; add missing catalog defs for mocks).
2. ~~Server switch logic and validation~~ — **done** for core switch + energy; **global cooldown** unified.
3. Owner-card dormancy mechanics — **next priority** (Phase 1.3).
4. Generator swap/pause behavior — **next** after dormancy baseline (Phase 1.4).
5. Cast-lock redirect integration checks — **next** (Phase 1.5).
6. Client UX for active/bench/dormant/switch state — partial (HandStore + mocktest); production HUD polish TBD.
7. Phase 1 full test matrix — **run / extend** (esp. switch vs cast, dormancy, generator races).
8. Profile schema hardening
9. Loadout assembler + legality gates
10. Phase 2 full sync tests

Do not start profile sync until Phase 1 battle behavior is stable.

---

## 5) Risk register (watch early)

- Hidden card leakage from benched owner cards.
- Race conditions between switch and enemy cast resolution.
- Double-generation during rapid switching.
- Confusing UI state for dormant cards or blocked switches.
- Profile/loadout drift between session and persistent state.

Mitigation:
- explicit server invariants,
- deterministic ordering,
- battle snapshot revision discipline,
- focused regression tests around switch windows.

---

## 6) Definition of done

Battle done:
- 3-summon roster works with deterministic switching and no rule violations.

Sync done:
- roster/cards/skills in session are fully derived from and validated against profile inventory data.

Quality done:
- no unresolved conflicts with CoreLog rules docs,
- test matrix green for phase implemented,
- clear user-facing UX for switch and dormancy states.
