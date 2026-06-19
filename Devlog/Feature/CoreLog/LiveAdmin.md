---
title: "Live admin & dev mocktest menus"
date: 2026-06-18
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/architecture
  - devlog/live-admin
packages:
  - janitor
  - react
related:
  - "[[Feature/CoreLog/LiveAdmin-Manifest]]"
  - "[[Feature/Moocktestlist/Mocktest-Structure]]"
  - "[[Tooling/Gui-Scrape-Workflow]]"
  - "[[Feature/CoreLog/Battle-Content-Suite]]"
  - "[[Feature/Architecture/DataService]]"
  - "[[Feature/Architecture/Remote-Networking-Patterns]]"
---

# Live admin & dev mocktest menus

Operator tooling split into **two lanes** with one similar panel layout:

| Lane | Key | Build | Policy | Purpose |
|------|-----|-------|--------|---------|
| **Mocktest menu** | **G** | `default.project.json` only (`*_mocktest`) | `MocktestPolicy` + experience operator | Feature dev harnesses (UI preview, radius spawn, …) |
| **Live admin** | **`]`** | Production + `src/client/ui/LiveAdmin` | `LiveAdminPolicy` + allowlist | Timed modifiers, spawn, world events on **real players** |

> [!warning] Security
> **Never** use mocktest remotes or `MocktestPolicy` on the live player path. Live admin uses **`Admin_*`** remotes with server-only allowlist in `src/server/config/LiveAdminConfig.luau`. Clients only **request** panel open; server returns `{ open, … }`.

---

## Architecture

```text
] key — LiveAdminBoot
        → Admin_RequestPanel (RemoteFunction)
        → LiveAdminApp (React)

[G] DevAdminMenuBoot.client (mocktest tree only)
        → DevAdmin_RequestPanel (RemoteFunction, mocktest server)
        → DevAdminMenuApp (React)

Server (live):
  LiveAdminPolicy.may(player, action)
  ModifierApplyService.apply → profile rewardModifierInstances | battle session (v1.5+)
  LiveAdminAudit.log

Server (mocktest):
  DevAdminMenuNetwork + MocktestRegistry.run(key)
```

**Authority:** client sends **intent** (target user id, modifier id, duration preset key). Server validates catalog, caps duration, writes profile/session, audits.

---

## Modifier apply (live admin)

Single pipeline per [[Feature/CoreLog/Battle-Content-Suite#4. Modifier system (single pipeline for boosts/debuffs)]]:

| `ModifierDef.scope` | v1 | Attachment |
|-------------------|-----|------------|
| `reward` | **Yes** | `profile.Data.Battle.rewardModifierInstances` (+ sync if in battle) |
| `player` (combat buff/debuff) | v1.5 in-battle / v2 out-of-battle | `BattleSession` / future `playerModifierInstances` on profile |
| `enemyMonster` | v1.5 spawn UI | World monster instance |

Admin applies **`modifierId` + duration preset** only — never client `value` / `op`.

---

## Live admin capabilities (roadmap)

| Action | Remote (planned) | v1 |
|--------|------------------|-----|
| Open panel | `Admin_RequestPanel` | Yes |
| Apply modifier | `Admin_ApplyModifier` | Reward scope |
| Spawn monster | `Admin_SpawnMonster` | v1.5 |
| Spawn summon | `Admin_SpawnSummon` | v1.5 |
| Set world event | `Admin_SetWorldEvent` | v1.5 |

Reuse prod modules: `PackRuntime`, `ZoneEncounterDirector`, `CatalogIndex` — not `Shared.Mocktest`.

---

## Repo layout

```text
src/server/config/LiveAdminConfig.luau
src/server/bootstrap/LiveAdmin/
  LiveAdminPolicy.luau
  LiveAdminAudit.luau
  ModifierApplyService.luau
  LiveAdminNetwork.luau
  LiveAdminBootstrap.luau

src/client/bootstrap/LiveAdminBoot.client.luau
src/client/ui/LiveAdmin/

src/client_mocktest/admin/
src/server_mocktest/admin/
```

---

## UI authoring (Studio → repo)

Live Admin panels use **`AdminPanelKit`** + **`AdminPanelTokens`** today (flat operator chrome). When adding image-heavy regions (previews, icons, custom slice buttons):

1. Define looks in **`StarterGui/UiClassLibrary/`** (orphan components first).
2. Layout in **`StarterGui/LiveAdmin_Scratch/`** (`Enabled = false`) — slots tagged `UiClass`, not per-row art.
3. Scrape to `tools/studio/Temp/Temp.md` — see **`[[Tooling/Gui-Scrape-Workflow]]`**.
4. Agents: **`@ui-class-pipeline`** + **`@studio-scrape-to-ui`**.

Do not ask for React-only drafts when asset/hover/equipped specs are unknown — Studio class + layout scrape is the source of truth.

---

## Exploit prevention checklist

- [ ] Allowlist / experience operator check on **every** `Admin_*` handler
- [ ] Catalog-only `modifierId` (`CatalogIndex.modifierExists`)
- [ ] Duration from server preset map; hard cap (`MAX_DURATION_SEC`)
- [ ] Rate limit apply remote
- [ ] Audit: `{ adminUserId, action, targetUserId, payload, ok, placeId }`
- [ ] `*_mocktest` omitted from `production.project.json`
- [ ] No `require(Mocktest*)` from `src/client` or `src/server` production trees

---

## Related

- Mocktest inventory: `[[Feature/Moocktestlist/Featurelist]]`
- Agent manifest: `[[Feature/CoreLog/LiveAdmin-Manifest]]`
