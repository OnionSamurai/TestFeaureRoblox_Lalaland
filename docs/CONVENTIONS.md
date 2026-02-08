# Package usage conventions

These packages are **prioritized for use** in this project. Prefer them when they fit the use case.

---

## 1. Janitor (cleanup)

- **Use whenever:** You create RBXScriptConnections, spawn threads, create Instances, or hold Promises that should stop when something is destroyed.
- **Rule:** Always consider Janitor for lifecycle cleanup to prevent memory leaks.
- **Doc:** [janitor.md](janitor.md)

---

## 2. Charm (state)

- **Use whenever:** You need shared or local state that multiple listeners or components react to.
- **Rule:** Prefer Charm atoms/selectors/effects over ad-hoc `local` state when more than one consumer needs the value.
- **Doc:** [charm.md](charm.md)

---

## 3. Sift (sets / unique collections)

- **Use whenever:** You need a collection of unique values (IDs, tags, flags, player lists).
- **Rule:** Use Sift.Set (fromArray, add, delete, has, merge, intersection, etc.) instead of manual table checks.
- **Doc:** [sift.md](sift.md)

---

## 4. Signal Plus (events)

- **Use whenever:** You need custom events or decoupled communication between modules.
- **Rule:** Prefer Signal Plus for custom signals; add connections to a Janitor so they disconnect on cleanup.
- **Doc:** [signalplus.md](signalplus.md)

---

## Summary

| Need           | Prefer        |
|----------------|----------------|
| Cleanup        | Janitor        |
| State          | Charm          |
| Unique sets    | Sift.Set       |
| Custom events  | Signal Plus    |

All other Wally packages are documented in [PACKAGES_OVERVIEW.md](PACKAGES_OVERVIEW.md) and in their individual docs in this folder.
