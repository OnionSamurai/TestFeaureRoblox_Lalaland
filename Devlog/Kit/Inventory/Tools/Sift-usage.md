# Sift usage for inventory-related features

Notes on which Sift module to use for common game features in inventory/tools.

---

## 1. Inventory (item counts)

**Feature:** Player has items with quantities (e.g. 5 Potions, 1 Sword).

**Use:** **Sift.Dictionary**

- **Data:** `{ Sword = 1, Potion = 5, Apple = 3 }` (itemId → count).
- **Dictionary.merge** — Apply server sync or patch.
- **Dictionary.set** — Set/update count for one item.
- **Dictionary.has** — “Does the player have this item?”
- **Dictionary.filter** — e.g. “Only items with count > 0” for UI.
- **Dictionary.keys** / **values** — List item IDs or counts for display.

---

## 2. Unlocked content / “have I ever had this?”

**Feature:** Track what the player has unlocked (items, achievements, levels) — “do they have it at all?” (no count).

**Use:** **Sift.Set**

- **Data:** Set of unlocked IDs, e.g. `{ Sword = true, BossKey = true }`.
- **Set.fromArray** — Build from save data.
- **Set.add** — Unlock something.
- **Set.has** — “Is this unlocked?”
- **Set.intersection** — e.g. “Which required keys does the player have?” for doors/quests.
- **Set.toArray** — List unlocked IDs for UI.

---

## 3. Hotbar / equipment slots (ordered slots)

**Feature:** Fixed slots (e.g. 1–9) where each slot holds one item ID; order matters.

**Use:** **Sift.Array**

- **Data:** Array of item IDs (or nil), e.g. `{ "Sword", "Potion", nil, "Apple" }` — index = slot.
- **Array filter/find** — “First empty slot,” “slots that have an item.”
- **Array map** — Build UI list from slot data.

---

## Summary

| Game feature           | Sift module   |
|------------------------|---------------|
| Inventory (item counts) | Dictionary   |
| Unlocked content       | Set          |
| Hotbar / slots (order) | Array        |

See `[[Tooling/package-docs/sift]]` for full API.
