---
title: "Data Storage Design: One Profile, Separate Logic Modules"
date: 2026-05-05
feature_area: architecture
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/architecture
packages:
  - profileservice
related:
  - "[[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Kit/Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Kit/Feature/README]]"
  - "[[Kit/Tooling/package-docs/profileservice]]"
  - "[[Kit/Feature/Architecture/Data-And-Profile/DataService]]"
---

> [!abstract] Wally packages in scope
> [[Kit/Tooling/package-docs/profileservice]] · index: [[Kit/Tooling/package-docs/PACKAGES_OVERVIEW]]
# Data Storage Design: One Profile, Separate Logic Modules

> **Agents:** `@data-service-profile`

Use **one profile per player** and **separate logic modules per data type** (Coin, Inventory, Stats, etc.).

---

## Rule

| Do | Don't |
|----|-------|
| One profile: `profile.Data = { Coins, Inventory, Stats }` | Multiple profiles/DataStore keys per player |
| Separate module per data type: `Coin.luau`, `Inventory.luau`, `Stats.luau` | All logic in one script |

---

## Why

- **One profile** — One `LoadProfileAsync` per join. Multiple keys = more round-trips, slower.
- **Separate modules** — Easier to find, test, and change. Each file has one job.

---

## Structure

```
server/bootstrap/
├── ProfileService.luau   # Loads profile, holds Profiles[player], wires modules
├── Coin.luau             # Coin remotes + logic (JumpForCoins, GetCoins, CoinsUpdated)
├── Inventory.luau        # Inventory remotes + logic
├── Stats.luau            # Stats remotes + logic
└── ...
```

---

## Profile Template

```lua
-- ProfileService.luau
local ProfileStore = ProfileService.GetProfileStore("PlayerData", {
    Coins = 0,
    Inventory = {},
    Stats = {},
})
```

---

## Module Interface

Each data module exposes:

- **`start(Profiles)`** — Wire remotes, use Profiles for data.
- **`onProfileLoaded(player, profile)`** — Initial sync (e.g. fire CoinsUpdated).
- **`onPlayerRemoving(player)`** — Clear per-player state.

```lua
-- ProfileService calls:
Coin.start(Profiles)
Coin.onProfileLoaded(player, profile)
Coin.onPlayerRemoving(player)
```

---

## Flow

```
Player joins → ProfileService loads profile → Stores in Profiles
→ Coin.onProfileLoaded (fire initial coins)
→ Coin.start wires JumpForCoins, GetCoins

Client jumps → JumpForCoins:FireServer() → Coin tries grant → CoinsUpdated
```

---

## Adding a New Data Type

1. Add `Inventory = {}` to profile template.
2. Create `Inventory.luau` with `start`, `onProfileLoaded`, `onPlayerRemoving`.
3. Add remotes in `Remotes/init.luau`.
4. Call `Inventory.start(Profiles)` etc. from ProfileService.

---

## See Also

- [Client-Server-State-Remote.md](../Networking/Client-Server-State-Remote.md) — `[[Kit/Feature/Architecture/Networking/Client-Server-State-Remote]]` — use RemoteEvent for client-detected state
- `[[Kit/Tooling/package-docs/profileservice]]` — ProfileService API
- `[[Kit/Tooling/package-docs/Roblox-Platform-Storage-Limits]]` — Creator Hub caps: place upload, DataStore, MemoryStore
