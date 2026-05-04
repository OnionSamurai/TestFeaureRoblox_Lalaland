# ProfileService

**Package:** `firebird702/profileservice` @ 1.1.0  
**Wally (server-only):** `profileservice = "firebird702/profileservice@1.1.0"`

DataStore profile module: load a profile **once** per server, read/write in memory, with periodic auto-save and session-locking. **Server-only** (in `ServerPackages`).

---

## Require (server only)

```lua
local ProfileService = require(path.to.ServerPackages.profileservice)
```

---

## Concepts

- **Profile** – One DataStore-backed data set, loaded once on the server, then read/written locally. Auto-saved on an interval and when the server is done with it.
- **Session-locking** – Prevents multiple servers from editing the same profile; avoids duplication/loss.

---

## Setup

1. **ProfileService.GetProfileStore(templateName, profileTemplate)** – Create a ProfileStore. `profileTemplate` is the default table when a new profile is created.
2. **profileStore:LoadProfileAsync(key, releaseLockHandler?)** – Load (or create) a profile by key (e.g. `"Player_" .. userId`). Returns a Profile or nil + error. Use `releaseLockHandler` for custom session-locking.
3. **Profile:ListenToRelease(callback)** – Called when the profile is released (e.g. player left, session lock released). Clean up and optionally save.
4. **Profile:Release()** – Release the profile (unlock, stop auto-save).
5. **Profile:SetMetaTag(tagName, value)** – Optional metadata (e.g. for GlobalUpdates).
6. **Profile.Data** – Your table; read/write freely. Changes are auto-saved.
7. **Profile:Save()** – Force save now (optional).

---

## Typical flow (player data)

```lua
local ProfileStore = ProfileService.GetProfileStore("PlayerData", {
    Coins = 0,
    Inventory = {},
})

local function onPlayerAdded(player)
    local key = "Player_" .. player.UserId
    local profile = ProfileStore:LoadProfileAsync(key)
    if not profile then return end

    profile:ListenToRelease(function()
        -- Player left or lock released; cleanup
        profile:Release()
    end)

    profile.Data.Coins += 10  -- Example: modify data
    -- Auto-save runs periodically; or call profile:Save()
end
```

---

## Docs and tutorials

- **Wiki:** [ProfileService wiki](https://madstudioroblox.github.io/ProfileService/)
- **Roblox library:** [ProfileService](https://www.roblox.com/library/5331689994/ProfileService)
- **YouTube:** [ProfileService tutorial playlist](https://www.youtube.com/playlist?list=PLUUm0OvGDjJ8_e8co48ngMJC4XwCaUIIH)

---

## Summary

- **GetProfileStore(name, template)** – Create store.
- **LoadProfileAsync(key)** – Load/create profile.
- **Profile:ListenToRelease(fn)** – Cleanup on release.
- **Profile.Data** – Your data table.
- **Profile:Release()** – Release lock and stop auto-save.
- **Profile:Save()** – Force save (optional).
