---
title: CoreLog — Battle HP bar UI (player vs summon)
date: 2026-05-06
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - devlog/battle-ui
related:
  - "[[Feature/CoreLog/Card-Summon-Battle-Core]]"
  - "[[TaskNotes/Tasks/UI]]"
  - "[[Tooling/Userassembly-Vibecode]]"
packages: []
---

> Authoritative runtime log for **where HP numbers come from** and **where bars render**. Sketch intent stays in **`Sketch/BattleUI/UI.md`** (`Summoon.canvas`).

## Product rule

| Surface | Shows | Hidden when |
|---------|--------|-------------|
| **Player column** (**`PlayerMountColumn`** in **`HudZone_MainParty`**) | Top: **`BattleEnergyCluster`** (energy + player HP). Bottom: stacked **summon** strips (**same row data** as battle). |
| **Explorer / no battle** | Player HP from **Humanoid** (`setWorldPlayerHp`). Summon belt HP + labels from **`SummonRosterSync`** snapshot → **`applyExplorationPartyMirror`** (**synthetic **`belt:<defId>`** ids** until combat snapshot replaces them). Energy bar shows **full** (**`explorationEnergy*`** caps from roster payload). |
| **In combat** | Same widgets; **`BattleStatePayload`** is authoritative (**`sum_*`** entity ids, energy 0 at session start v1, regen as sim). |

**No longer:** snapshot **`playerHpCurrent`** must never mirror summon orb HP (legacy mux removed). Summon combat HP lives on **`summons`** entries (+ roster metadata). Explorer uses **mirror** layer only while **`battleSessionId`** is empty.

### Energy (explorer vs combat)

- **Explorer HUD**: `HandSessionStore.applyExplorationPartyMirror` sets **`energyCurrent = energyMax`** using **`explorationEnergyMax`** / **`explorationRegenPeriod`** on **`SummonRosterStateUpdated`** (**not** combat authority).
- **Combat start**: server **`BattleSession`** seeds **`currentEnergy`** with **`computeInitialCombatEnergy`** (**v1: 0**; extend for equipment / summon innate there only).

## Data (server → client)

| Field | Meaning |
|-------|---------|
| `BattleStatePayload.playerHpCurrent` / `playerHpMax` | **Player** HP only (`BattleSession.buildSnapshot`; `Types.luau` comment authoritative). |
| `BattleStatePayload.summons` | **`SummonSnapshot`[]** (`summonEntityId`, `summonDefId`, `label`, `hpCurrent`, `hpMax`, …). |
| `summonRoster.rosterSummonDefIds` | Slot order for Summon **1–3** (match summon rows by `summonDefId`; prefer **`activeSummonEntityId`** tie-break). |
| Roster **`SummonRosterStateUpdated`** | Adds **`explorationEnergyMax`**, **`explorationRegenPeriod`**, and per-**`beltSlots[]`** **`hpCurrent` / `hpMax`** for explorer HUD (see **`SummonRosterSync.buildPayload`**). |

**Implementations:** `src/server/Battle/BattleSession.luau` (`buildSnapshot`), `src/shared/Battle/Types.luau` (`BattleStatePayload`).

## Client wiring

| Piece | Role |
|-------|------|
| **`HandSessionStore`** | Maps snapshot → **`BattleView`**. **`applyExplorationPartyMirror`** hydrates belt + full energy when idle (from **`SummonRosterStore`**). |
| **`HandApp`** | Passes snapshot fields into **`HandChrome`** props; **`DragRayDebug`**, **`HudBattleDesignCanvas`** (see below). |
| **`CardHand.bootstrap`** (`CardHand.luau`) | Creates **`ScreenGui` `CardHand`**; subscribes to **`SummonRosterStore`** to refresh mirror when roster/vitality changes; battle end / exit calls **`maybeApplyExplorationPartyMirror`**. |
| **`HandChrome`** (`HandChrome.luau`) | **`HudZone_MainParty`**: **`PlayerMountColumn`** (**`UIListLayout`**) = **`BattleEnergyCluster`** + **`summonHpStripStacked`** ×3. See **Summon strip layout** for `SummonBodyUI` vs player cluster. |
| **`BattleEnergyCluster`** | Energy + **player** HP bar + label (**`PlayerBodyUI`** from scrape); summon HP bars are **below** in the column (`SummonBodyUI` — different frame tree). |
| **`HudBattleDesignCanvas`** (`HandApp`) | **`REFERENCE_WIDTH`×`REFERENCE_HEIGHT`** subtree + **one** **`UIScale`** = **`computeUniformDesignScale`** — WYSIWYG vs 1920×1080 authoring. Children: **`HandChrome`** + **`HudZone_BottomStripe`**. |
| **`CardHandMaster.luau`** | Design px: **`HUD_MAIN_PARTY_*`**, **`HUD_SUMMON_*`**, **`HUD_TOP_CLUSTER_*`**, **`HUD_PLAYER_CLUSTER_*`**; scrape → paste via **`BattleHud-Layout-1080p.md`**. |

**Monster** HP / shield + **world ATK cooldown wheel:** **`MonsterWorldHud`** (`MonsterWorldHud.luau`) — **billboard**, not **`HandChrome`** (do not confuse with summon strip HP).

## Summon strip layout (HUD)

Authoritative pasted metrics live in **`tools/studio/Temp/Temp.md`** (scraper output). Two different peaches:

| Partition | Outer frame (`CardHandMaster`) | Inner body |
|-----------|--------------------------------|------------|
| **Player** | `HUD_PLAYER_CLUSTER_W` × `HUD_PLAYER_CLUSTER_H` (height sized for orb + portrait **negative offsets** outside the peach); **`BattleEnergyCluster`**. | **`PlayerBodyUI`** |
| **Each summon slot** | `HUD_SUMMON_SLOT_W` (353) × `HUD_SUMMON_SLOT_H` (102) — **not** the player width. | **`SummonBodyUI`** (330 × 85, position/size from scrape) |

- **Portrait + small orb**: under **`SummonBodyUI` → `Profile`**, with **`Portrait`** + **`Orb`** `ImageLabel`s (placeholder asset until roster supplies ids). **`ClipsDescendants = false`** on the summon stack / `SummonBodyUI` so negative profile offsets are not clipped.
- **HP text**: **one** readout — centered **`HpOverlay`** `TextLabel` **inside** the HP bar frame (no separate giant “HP label” above the bar; that overlapped the summon name and read as **duplicate** text).
- **Summon name**: separate label in the top band of `SummonBodyUI`, above the bar region.
- **Active summon**: when **`activeSummonEntityId`** is set **and** it matches **one** of the three resolved slot rows, **other** visible slots use **`BackgroundTransparency = 0.5`** on the HP **track** and **fill** (`dimInactiveSummonHpBars`). If the id matches **no** slot, nothing is dimmed (stale id safe). Active row keeps UI stroke (existing).

**Scraper note:** default **`sketch`** preset on **`GuiHierarchyScraper_Standalone.luau`** — party column has **both** `PlayerBodyUI` and `SummonBodyUI`; scrape each branch. See **`[[Tooling/Gui-Scrape-Workflow]]`**.

## Studio ↔ repo (“user = eyes”)

1. **Do not stack** StarterGui scratch **`HP bar`** with runtime **`CardHand`** — disables duplicate overlays during playtests.
2. **`GuiHierarchyScraper_Standalone.luau`** (`PRESET = "sketch"`) → **`tools/studio/Temp/Temp.md`**; paste math in **`tools/studio/BattleHud-Layout-1080p.md`**.
3. Paste outer **`Main GUi`** position into **`HUD_MAIN_PARTY_POS_X` / `HUD_MAIN_PARTY_POS_Y`** (`CardHandMaster`).

## Related

- **`[[Sketch/BattleUI/UI]]`** — zone sketch  
- **`[[Feature/CoreLog/Card-Summon-Battle-Core]]`** — battle lifecycle, snapshot scope  
- **`tools/studio/BattleHud-Layout-1080p.md`** — scraper workflow  
- **`[[Tooling/Gui-Scrape-Workflow]]`** — preset guide
