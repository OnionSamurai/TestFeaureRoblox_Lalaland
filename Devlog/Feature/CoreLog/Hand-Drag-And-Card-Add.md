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

- **`handMax`** should be **server-driven** (buffs / debuffs), not inferred only on the client.
- **Shrink while full:** Server defines **what is discarded** (e.g. from the end, or player choice validated on the server).
- **Single mutator:** One code path updates hand + cap; use **seq** so stale client merges are ignored.
- **Races:** Summon output, draw, and play in the same tick — **serialize** mutations on the server.

---

## 6. Code references

| Topic | Location |
|--------|-----------|
| Battle-only mount / opening hand | `src/client/bootstrap/CardHand.luau` |
| Hand list + draw epoch | `src/client/ui/CardHand/HandSessionStore.luau` |
| Drag + raycast | `src/client/ui/CardHand/HandApp.luau`, `CardHandConfig` |
| Per-card draw spring | `src/client/ui/CardHand/HandCard.luau` |
| Proximity test enter/exit battle | `src/client/BattleModeTest.client.luau` |
| Core loop, energy, generator | [Card-Summon-Battle-Core.md](Card-Summon-Battle-Core.md) |

---

## Changelog

| Date | Note |
|------|------|
| 2026-04-03 | Initial doc: drag/hover, mutations during drag, opening vs mid-battle card add, dynamic cap notes, code map. |
