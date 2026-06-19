---
title: "Hand UI — drag, hover, and adding cards"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/battle
  - game/card-hand
packages:
  - janitor
  - react
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!abstract]- janitor
> **Why:** Drag / overlay teardown.

> [!abstract]- react
> **Why:** Card hand UI.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Hand UI — drag, hover, and adding cards

Companion to [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md). Captures **client UX**, **interaction edge cases**, and **how cards enter the hand** so implementation stays aligned with server authority and battle-only UI.

---

## Scope

- In-battle **hand UI** (`src/client/ui/CardHand/` — `HandApp`, `HandCard`, bootstrap `CardHand`).
- **Normal join** does not show this layer; see **Card-Summon-Battle-Core.md §0**.

---

## 1. Drag (mouse down → release, card stays in hand)

- **Behavior:** The card does **not** follow the cursor. On **release**, a **penetrating ray** from the camera through the mouse skips hits until an ancestor has the configured **summon** tag (`CardHandConfig.MONSTER_TAG`, `raycastFirstMonsterAlongRay`).
- **Payload:** Prefer **`cardId`** and **stable identity**, not only slot **index** (indices shift when the hand list changes).
- **While dragging:** UI may show hover lift and border sprite **hold** state (e.g. faster border animation FPS).

---

## 2. Hand list changes during drag

If the hand **mutates** (server snapshot, discard, draw) while the player holds **mouse button 1**, **index-only** logic can target the wrong card or a removed card.

**Mitigations (choose one policy and apply consistently):**

- **Freeze by id:** On press, store `{ cardId, handRevisionOrSeq }`. On release, if `cardId` is no longer in hand or revision/seq does not match, **cancel** play / target resolution.
- **Or:** Resolve by `cardId` only if that id is still present; do not trust slot index for authority.

---

## 3. Hover and border animation

- **Risk:** After a hand update, **`MouseLeave`** may not run; hover can look **stuck**.
- **Mitigation:** On **any hand snapshot / list change**, clear hover (or clear if `hoveredCardId` is not in the current hand).

---

## 4. Adding cards and draw animation

### Opening battle (current prototype)

- Hand starts **empty** (`HandSessionStore.resetBattle` + mount `HandApp`).
- After mount, **`playOpeningHand(cards)`** (e.g. from `task.defer` in `bootstrap/CardHand.luau`) clones the list and bumps **draw wave epoch** so each `HandCard` runs the **staggered draw** (hidden → spring in).
- HUD **hand count** follows the same store (`0` → `#cards`).

Config source for test data: `CardHandConfig.BATTLE_TEST_OPENING_HAND`.

### Mid-battle adds (future)

- **Authority:** Server; client applies **snapshots** or **ordered deltas** with **seq / version**.
- **Animation:** Decide per UX: bump wave only for **new** cards (may need per-card “intro” flags), or a full-hand **re-wave** (similar to dev **O/F** → `HandSessionStore.bumpDrawWave`).

---

## 5. Dynamic max hand size (design; not fully implemented in UI)

- **`handMax`** is a **summon innate** (typical **1** or **2** in target design; mock may still use **4** globally) and must be **server-driven**, not inferred only on the client.
- **Shrink while full:** Server defines **what is discarded** (e.g. from the end, or player choice validated on the server).
- **Single mutator:** One code path updates hand + cap; use **seq** so stale client merges are ignored.
- **Races:** Wheel draw, play, and summon switch in the same tick — **serialize** mutations on the server.

---

## 6. Code references

| Topic | Location |
|--------|-----------|
| Battle-only mount / opening hand | `src/client/bootstrap/CardHand.luau` |
| Hand list + draw epoch | `src/client/ui/CardHand/HandSessionStore.luau` |
| Drag + raycast | `src/client/ui/CardHand/HandApp.luau`, `CardHandConfig`, `MonsterEncounterHost.luau` |
| Per-card draw spring | `src/client/ui/CardHand/HandCard.luau` |
| Proximity test enter/exit battle (mocktest) | `src/client_mocktest/battle/BattleModeHarnessMocktest.client.luau` |
| Core loop, energy, deck draw | [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) |
| Inventory UI (non-battle) | `src/client/ui/Inventory/`, `src/client/bootstrap/InventoryUI.luau` |

---

## 7. Challenging problems solved (encounter ray + drag outline)

**Context:** Card drag uses an **Include** raycast scoped to the session monster so baseplate / world does not steal hits. Debug showed `monsterPreview` active and a logged host (e.g. `Workspace.Devourer3`) but **no `targetId` / hit part** and **drag cancelled (no monster target)** — plus a separate symptom where **the entire scene** seemed outlined as soon as drag started.

### A. Single “matching host” was too narrow

- **Symptom:** Session matched attrs on **multiple** tagged roots (or geometry lived under a different root than the first `findMatchingHost` hit), so **Include** only one `Model` meant the ray never registered a valid `monster` hit on the mesh under the cursor.
- **Fix:** `MonsterEncounterHost.collectSessionMonsterIncludeRoots` gathers **every** tagged host whose `MonsterId` / `BattleTargetId` matches the session (with fallback to prior single-host behavior). `CardHandConfig.raycastSessionMonsterIncludesFirst` uses `FilterDescendantsInstances = roots`, resolves **`hostContainingPartAmong`** per hit, and runs **`findTaggedMonsterTargetIdWithinHost`** with **`computeSkipOuterEncounterShell`** for that root. `HandApp` routes encounter drags through this path; allowlist + pierce remains the non-encounter fallback. **`sessionMonsterHitParts`** filters the same way so allowlist mode stays session-scoped.

### B. `Highlight` with `Adornee = nil` parented under `Workspace`

- **Symptom:** On card press / before a valid ray hit, drag outline **flashed or stuck** outlining **huge swaths** of the world.
- **Cause:** A `Highlight` with **`Parent = Workspace`**, **`Enabled = true`** (default), and **`Adornee = nil`** can produce **broken / over-broad** highlighting in Studio until a real part is assigned.
- **Fix:** Create the drag `Highlight` with **`Enabled = false`**. Each frame: **`Enabled = true`** and set **`Adornee`** only when `dragTargetHighlightAdornee` returns a **`BasePart`**; otherwise **`Enabled = false`** then clear **`Adornee`**.

### C. Studio noise unrelated to this repo

- Errors under **`sabuiltin_Assistant.rbxm`** / **`DMNetworking` `StudioNetworking`** (`unpack` got `nil`) come from **Roblox Studio’s Assistant** plugin, not from `Feature_dev`. Update Studio, restart, or adjust MCP/Assistant integration if it spams the console.

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-07 | §7: multi-root session Include ray + `Highlight` nil-adornee/`Enabled` pitfall; Assistant stack trace note. |
| 2026-04-03 | Initial doc: drag/hover, mutations during drag, opening vs mid-battle card add, dynamic cap notes, code map. |
