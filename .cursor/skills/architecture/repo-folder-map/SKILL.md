---
name: repo-folder-map
description: >-
  [Luau][Roblox][Architecture] Repo folder map — where files go in src/server, src/client,
  src/shared, bootstrap/, Remotes/, Battle/Data. Use when placing a new module, unsure server vs
  client vs shared path, adding bootstrap, or mapping Rojo layout. Complements @feature-module-packing
  (how to pack one feature). Read Devlog/Feature/Architecture/Server-Namespace-Hierarchy.md. NOT for
  security placement (shared-vs-server-security) or save/profile writes (data-service-profile).
disable-model-invocation: true
---

# Repo folder map

**Where** files live. `@feature-module-packing` covers **how** to structure inside a feature.

**Canonical doc:** `Devlog/Feature/Architecture/Server-Namespace-Hierarchy.md`

---

## Rojo roots

| Repo path | Studio | Role |
|-----------|--------|------|
| `src/server/` | `ServerScriptService.Server` | Authority, AI, battle session, profile load |
| `src/client/` | `StarterPlayerScripts.Client` | Input, UI, local VFX playback |
| `src/shared/` | `ReplicatedStorage.Shared` | Types, pure helpers, view labels — **client-visible** |
| `src/server_mocktest/` | `ServerScriptService.Mocktest` | Dev-only server harness (`battle/`, `summon/`, `vfx/`) |
| `src/client_mocktest/` | `StarterPlayerScripts.Mocktest` | Dev-only client harness (`ui/CardHand/`, `battle/`, `summon/`) |
| `src/shared/Mocktest/` | `ReplicatedStorage.Shared.Mocktest` | Reusable mock blocks (no remotes/policy) |

**Mocktest structure:** `Devlog/Feature/Moocktestlist/Mocktest-Structure.md` · **inventory:** `Devlog/Feature/Moocktestlist/Featurelist.md` · **agent:** `@mocktest-feature-mirror`

**Omitted** from `production.project.json`. Production `src/client/` and `src/server/` must not `require` `*_mocktest` or `Shared.Mocktest`.

---

## Server tree (typical)

```text
src/server/
  Main.server.luau          -- app entry; no feature logic
  Remotes/init.luau         -- create RemoteEvent/Function names early
  bootstrap/
    Core/                   -- ProfileService, data-ready (blocking phase)
    Economy/                -- coin, inventory feature bootstraps
    Gameplay/               -- (grow here)
  Battle/                   -- session, network, skill system, StateManager
  Battle/Data/              -- authoritative card/monster/zone defs only
  config/                   -- server config tables
```

---

## Client tree (typical)

```text
src/client/
  Main.client.luau          -- phased startCore / startGameplay / startUI
  bootstrap/
    Core/                   -- (optional)
    Gameplay/               -- mechanics listeners
    UI/                     -- HUD bootstraps
    World/                  -- e.g. Environmment/IceSlide
  ui/                       -- React / ScreenGui features (CardHand, etc.)
  vfx/                      -- client VFX set triggers
```

---

## Shared tree (typical)

```text
src/shared/
  Battle/Types.luau, View/, Targeting/, Modifiers/
  World/                    -- feature workers safe to replicate (IceSlide workers)
  vfx/                      -- VfxManager, orchestrators
  Debug/                    -- DebugLog
  config/                   -- non-secret policy (LogPolicy, MocktestPolicy)
  Mocktest/                 -- dev blocks only (battle/, summon/); prod must not require
```

**Never** put authoritative defs or validation in `shared` — `@shared-vs-server-security`.

---

## Placement checklist

| Adding… | Put it… |
|---------|---------|
| New remote name | `src/server/Remotes/init.luau` |
| Card/monster def | `src/server/Battle/Data/<Kind>/` + Registry |
| Battle heal/damage apply | `src/server/Battle/` + `StateManager` |
| Client hand / battle UI | `src/client/ui/` + `bootstrap/CardHand` |
| Reusable raycast/math | `src/shared/<Domain>/` if pure |
| Feature `start()` | `src/client/bootstrap/` or `src/server/bootstrap/` |
| App startup order | `Main.client` / `Main.server` only |

---

## Bootstrap grouping (scale)

When `bootstrap/` exceeds ~15 modules:

```text
bootstrap/Core/ | Gameplay/ | UI/ | World/   (client)
bootstrap/Core/ | Gameplay/ | Economy/       (server)
```

Entry scripts stay flat requires; only folders group.

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Workers inside feature folder | `@feature-module-packing` |
| shared vs server security | `@shared-vs-server-security` |
| New remote handler | `@remote-networking` |
| Profile / coin persistence | `@data-service-profile` |
| Mocktest placement / mirror | `@mocktest-feature-mirror` |
| Mocktest layers & folders | `Devlog/Feature/Moocktestlist/Mocktest-Structure.md` |
