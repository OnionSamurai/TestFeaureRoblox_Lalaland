# Sift

**Package:** `sah31m/sift` @ 0.0.9  
**Wally:** `sift = "sah31m/sift@0.0.9"`

Set utilities: unique collections represented as `{ [value] = true }`. **Use Sift whenever you need a set of unique values** (IDs, tags, flags, etc.) instead of manual table checks.

---

## Require

```lua
local Sift = require(path.to.Packages.sift)
local Set = Sift.Set
```

---

## Set representation

A set is a table where keys are the members and values are `true`:

```lua
local set = { hello = true, world = true }
```

---

## Core functions

### Create

- **fromArray(array)** / **fromList(array)** – Array → set (duplicates removed).

```lua
local set = Set.fromArray({ "a", "b", "a" })  -- { a = true, b = true }
```

### Add / delete

- **add(set, ...values)** – New set with extra values.
- **delete(set, ...values)** / **subtract(set, ...)** – New set with values removed.

```lua
local s = Set.add({ hello = true }, "world")
local s2 = Set.delete(s, "hello")
```

### Query

- **has(set, value)** – Whether value is in the set.

```lua
Set.has(set, "hello")  -- true
```

### Combine / transform

- **merge(...sets)** / **join(...)** / **union(...)** – One set containing all keys from all sets.
- **intersection(setA, setB)** – Set of keys in both.
- **difference(setA, setB)** – Keys in A but not in B.
- **differenceSymmetric(setA, setB)** – Keys in exactly one of A or B.
- **filter(set, predicate)** – New set with only keys where `predicate(value)` is true.
- **map(set, mapper)** – New set with keys transformed by `mapper(value)`.

```lua
local a = Set.fromArray({ "a", "b", "c" })
local b = Set.fromArray({ "b", "c", "d" })
Set.merge(a, b)           -- { a, b, c, d }
Set.intersection(a, b)   -- { b, c }
Set.difference(a, b)      -- { a }
Set.differenceSymmetric(a, b)  -- { a, d }
```

### Subset / superset

- **isSubset(small, large)** – All keys of `small` in `large`?
- **isSuperset(large, small)** – All keys of `small` in `large`?

### Convert

- **toArray(set)** – Array of set keys.

### Other

- **isEmpty(set)** – No keys.
- **copy(set)** – Shallow copy.

---

## Example: unique player IDs

```lua
local playersInZone = Set.fromArray({})
-- When player enters:
playersInZone = Set.add(playersInZone, player.UserId)
-- When player leaves:
playersInZone = Set.delete(playersInZone, player.UserId)
-- Check:
if Set.has(playersInZone, player.UserId) then ... end
```

---

## Example: tags / flags

```lua
local tags = Set.fromArray({ "admin", "vip" })
if Set.has(tags, "admin") then ... end
tags = Set.add(tags, "moderator")
tags = Set.delete(tags, "vip")
```

Sift functions return **new** sets; they do not mutate the input (immutable style). Reassign the result when you need to “update” the set.
