---
title: "Custom Equipment Pipeline — study case & implementation log"
date: 2026-06-02
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
  - game/equipment
  - weapon/grip
  - weapon/motor6d
  - weapon/special-sets
packages:
  - janitor
related:
  - "[[Feature/CoreLog/Equipment/README]]"
  - "[[Feature/CoreLog/Equipment/Gripping-System]]"
  - "[[Feature/CoreLog/Asset-Manager-Spec]]"
  - "[[Sketch/Animation/LeftHandSword-L-Key-Test.server]]"
  - "[[Sketch/Animation/Sword-Model-Axes-Spec]]"
  - "[[Sketch/Animation/Challenge]]"
  - "[[Sketch/Animation/Template animation]]"
---

> [!abstract] Purpose
> Single CoreLog study note for the **custom equipment attach pipeline** built in Sketch + `src/shared/equipment/`: what we implemented, hard questions we answered, lessons from Studio, and what is **not** shipped yet. **Formal contract:** [[Feature/CoreLog/Equipment/Gripping-System]] (synced). This doc is the **narrative + Q&A archive**.

# Custom Equipment Pipeline — study case

**Scope:** non-default `Tool` equip — load bundle → snap to character mount → optional dual-track animation sets. **Out of scope here:** stat progression, inventory UI, full `EquipmentService` (see [[Feature/CoreLog/Game-Design#7) Equipment Progression (Staff/Hat/Cloak)]] / [[Feature/CoreLog/Upgrade-System]]).

---

## 1. What we set out to do

| Goal | Meaning |
|------|---------|
| **Custom equip** | Spawn gear model at runtime; attach via **Motor6D** (or future weld profiles), not `Backpack` / `Tool.Equipped`. |
| **Swappable meshes** | Same attach + animation pipeline across weapons; only mesh, grip offset, and optional sets change. |
| **Copy-paste test** | L-key (and number keys) prototype in Sketch to prove bundle load, snap, and set playback in any place. |
| **Reusable tools** | Central modules under `src/shared/equipment/` — not logic inside each bundle. |

---

## 2. What is implemented today

### 2.1 Shared modules (`ReplicatedStorage.Shared.equipment`)

| Module | Responsibility |
|--------|----------------|
| `GripContract.luau` | R15 hand profiles: `handRight`, `handLeft`; constants `Pivotbone`, `Grip`. |
| `WeaponGripAttach.luau` | Resolve snap anchor, Motor6D attach, `isWeaponModel()` for bundle discovery. |
| `WeaponSpecialContract.luau` | Scan optional `Special/Set1..Set24`; read `Char` + `Weapon` per set. |
| `WeaponSetPlayer.luau` | Play one set index (Humanoid + weapon `AnimationController`); log set catalog. |

> [!note] Path
> Repo: `src/shared/equipment/*.luau` — synced via Rojo `Shared`.

### 2.2 Sketch test scripts

| Script | Role |
|--------|------|
| `Devlog/Sketch/Animation/LeftHandSword-L-Key-Test.server.luau` | Server: `LoadAsset`, equip, attach, play set by index. |
| `Devlog/Sketch/Animation/LeftHandSword-L-Key-Test.local.luau` | Client: L + keys → `FireServer(setIndex)`. |

**Test bundle id used in sketch:** `90978004260182` (update when re-uploading).

**Client key map (test only):**

| Input | Set |
|-------|-----|
| `L` | Set1 (equip + play) |
| `1`–`9` | Set1–Set9 |
| `0`, `-`, `=` | Set10–Set12 |
| `F1`–`F12` | Set13–Set24 |

### 2.3 Attach behaviour (working)

1. Server caches template in `ServerStorage` (clone from `InsertService` box — parent is locked on load).
2. On request: clone weapon → anchor parts → parent to character → snap → Motor6D → unanchor.
3. `equipping` flag + anchor-until-motor prevents spam-key duplicate drops.
4. Clears equipped model on `CharacterAdded` / `PlayerRemoving`.
5. Logs `snapMode`: `pivotBone` or `gripAttachment`.

### 2.4 Animation behaviour (working when authored correctly)

- **Char** → `Humanoid` / `Animator` ← must be published from **R15 character** rig.
- **Weapon** → weapon `AnimationController` / `Animator` ← must be published from **weapon bone rig**.
- Server plays both tracks; warns if `track.Length` stays 0 after ~3s.
- Warns if Char and Weapon share the same `AnimationId`.

---

## 3. Bundle contracts (authoring)

### 3.1 Rigged weapon (skinned + optional animation)

```text
WeaponModel (Model)
  MeshPart …
    Pivotbone (Bone)
      WeaponRig …
  AnimationController          (+ Animator created at runtime if missing)
  Special/                     optional
    Set1/
      Char     (Animation)
      Weapon   (Animation)
    Set3/                      sparse OK — no Set2 required
    …
    Set24/                     hard cap
```

- **Snap:** `Pivotbone` — prefer `WorldCFrame` offset on skinned meshes (see §5).
- **Sets:** up to **24** folders named `Set1` … `Set24`; each needs `Char` + `Weapon`.

### 3.2 Pure mesh weapon (no bones, attach-only or hat/staff static)

```text
WeaponModel (Model)
  MeshPart
    Grip (Attachment)          at hilt / hold point — same role as Pivotbone position
```

- **No** `Pivotbone`, **no** `Special/` required.
- **Snap:** weapon `Grip` ↔ hand `RightGripAttachment` / `LeftGripAttachment`.
- Equip logs: *attach only — weapon has no Special sets*.

### 3.3 Dual sword (one equip item, one parent bundle) — **designed, not coded**

```text
DualKatanaBundle (Model)
  RightBlade (Model)             full single-weapon contract each
    Grip or Pivotbone
    Special/ …
  LeftBlade (Model)
    Grip or Pivotbone
    Special/ …
```

- **Equipment def** appoints which child → which hand (see §6).
- **Central code** clones parent once, `WeaponGripAttach` twice, `playSet` Char once + Weapon on each blade.

### 3.4 Naming evolution (historical)

| Was | Now | Why |
|-----|-----|-----|
| `Skill1` … `Skill12` | `Set1` … `Set24` | “Set” = idle / run / slash / emote — not combat skill id. |
| `Skills/` folder | `Special/` folder | Optional special animation layer per weapon. |

---

## 4. Architecture decisions (study cases)

### 4.1 Script inside bundle vs appointment vs attributes?

**Question:** Right hand, left hand, dual, legging, head — who decides position?

**Answer:**

| Layer | Owns |
|-------|------|
| **Bundle** | Geometry only: mesh, `Grip` / `Pivotbone`, optional `Special/`. |
| **Equipment def** | **Appointment:** slot, mount profile, per-item `tuning`, dual child names. |
| **MountContract / GripContract** (planned extension) | **How** each slot attaches on R15 (part names, attachment names, motor names). |
| **Central attach code** | Always runs snap + Motor6D — **never** per-bundle scripts. |

Optional **Attributes** on bundle (`SuggestedMount`, etc.) = Studio import / validation hints only — **not** production source of truth.

See [[Feature/CoreLog/Equipment/Gripping-System#6. Data shape (equipment def)]].

---

### 4.2 Dual sword — two models inside one bundle?

**Question:** How to manage left + right sword in one asset?

**Answer:**

1. One **rbxassetid** = parent container model.
2. Two child models (`RightBlade`, `LeftBlade`) — each obeys single-weapon contract.
3. Equipment def:

```lua
mount = {
  mode = "dual",
  parts = {
    { childName = "RightBlade", profile = "handRight", tuning = CFrame.new() },
    { childName = "LeftBlade", profile = "handLeft", tuning = CFrame.new() },
  },
}
```

4. Runtime: clone parent → attach each child → play **Char once** + **Weapon on both** for same `SetN`.

**Avoid:** scripts in bundle; two separate equip IDs for one dual set; one merged mesh with two grips only (bad for swaps).

---

### 4.3 Optional `Special/` — sparse and empty?

**Question:** Must every weapon have 24 sets?

**Answer:** No.

- `Special/` may be **missing** or **empty** → attach only.
- Sets may be **sparse** (`Set1`, `Set5` only).
- Cap is **24** when authored; no warning if folder absent.

---

### 4.4 Server vs client for load and playback?

**Question:** Where should `LoadAsset` and animation run?

**Answer (sketch / current test):**

- **`InsertService:LoadAsset`** — server only.
- **Equip + attach + play set** — server (reliable for copy-paste test).
- **Client** — input only (`FireServer(setIndex)`).

Production may move **visual** attach/anim to client with server authority on *which* item is equipped — not decided yet.

---

## 5. Lessons learned (Studio pain points)

| Symptom | Cause | Fix |
|---------|--------|-----|
| Weapon drops / duplicates on spam key | Re-equip before Motor6D; physics | `equipping` flag; anchor parts until motor written. |
| `LoadAsset` parent locked | Roblox load box | Clone template into `ServerStorage`; destroy box. |
| Snap math perfect but mesh visually wrong | Skinned mesh: `Pivotbone.Transform = 0` but `WorldCFrame` offset | Snap via `handle.CFrame:ToObjectSpace(pivot.WorldCFrame)`; **or** set mesh origin at hilt in Blender. |
| Motor6D on bone fails | API: Part0/Part1 must be **BasePart** | Joint handle part; place joint with C0/C1 at grip. |
| `Char len 0` | Char anim published from **weapon rig** | Re-publish from R15 Humanoid. |
| `Weapon len 0` / no motion | Same id on Char+Weapon; or no Animator | Two publishes; ensure `Animator` under `AnimationController`. |
| Animations not playing | Old client script; server only `FireClient` | Single pipeline: server plays both tracks (current sketch). |
| `LoadAnimation` nil | Bundle had `AnimationController` without `Animator` | Runtime creates `Animator` when playing sets. |
| KeyframeSequence in bundle | Not playable at runtime | Publish `Animation` with `AnimationId`. |

---

## 6. Planned equipment def shape (not fully wired)

Conceptual — aligns with [[Feature/CoreLog/Equipment/Gripping-System#6. Data shape (equipment def)]]:

```lua
return {
  id = "gear_dual_katana_t1",
  slot = "dualHand",                    -- handRight | handLeft | head | legging | staff | …
  assetBundle = { model = "rbxassetid://…" },
  mount = {
    mode = "dual",                      -- "single" | "dual"
    parts = {
      { childName = "RightBlade", profile = "handRight", gripName = "Grip", tuning = CFrame.new() },
      { childName = "LeftBlade", profile = "handLeft", gripName = "Grip", tuning = CFrame.new() },
    },
  },
}
```

Single one-hand example:

```lua
mount = { mode = "single", profile = "handRight", tuning = CFrame.new() }
```

---

## 7. What we have **not** done yet

### 7.1 Code / production

- [ ] **`MountContract.luau`** — profiles for `head`, `legLeft`, `legRight`, `back`, `dual` orchestration.
- [ ] **`EquipmentMount.luau`** — `attachFromDef(char, bundleModel, mountSpec)`; **`attachDual`**.
- [ ] **`WeaponSetPlayer.playSetDual`** — Char once + Weapon per blade.
- [ ] **`EquipmentService`** (server) — authoritative equip state, validation, replicate equipped id.
- [ ] **Client equip path** — optional client-side attach/VFX; server authority.
- [ ] **Janitor** per equip lifecycle in production (motors, models, tracks) — see `[[Tooling/package-docs/janitor]]`.
- [ ] **Wire L-key test** to read mount from a test equipment def instead of hardcoded `handRight`.
- [ ] **Extend** `src/server/Data/Battle/Equipment/Registry.luau` with `assetBundle` + `mount` fields.

### 7.2 Authoring / tooling

- [ ] Studio **validator** — bundle has `Grip` or `Pivotbone`; `Special/SetN` has Char+Weapon; dual children named in def.
- [ ] **Batch import** — map bundle Attribute `SuggestedMount` → equipment def draft.
- [ ] **Blender export** — mesh origin at grip; document in [[Sketch/Animation/Sword-Model-Axes-Spec]].
- [ ] Re-upload test bundle: move legacy root `Skill1` → `Special/Set1`.

### 7.3 Docs sync

- [x] Merge **`Special/`**, mesh **`Grip`**, and study lessons into [[Feature/CoreLog/Equipment/Gripping-System]] (this doc stays the Q&A archive).
- [ ] Resolve open questions in Gripping-System §11 (left/right standard, baked vs live `c1`, Model B default).

### 7.4 Gameplay integration

- [ ] Combat **animation markers** (`Hit`, `TrailStart`, …) on character sets.
- [ ] Link equip slots to [[Feature/CoreLog/Upgrade-System]] gear lanes (staff / hat / cloak).
- [ ] Asset Manager load gates before visible equip — [[Feature/CoreLog/Asset-Manager-Spec]].

---

## 8. Responsibility split (reference)

```mermaid
flowchart TB
  subgraph bundle [Bundle — art]
    M[Mesh + Grip or Pivotbone]
    S[Special/SetN optional]
  end
  subgraph def [Equipment def — appointment]
    D[slot + mount.parts + tuning]
  end
  subgraph shared [Shared — mount profiles]
    G[GripContract / MountContract]
  end
  subgraph runtime [Runtime — central]
    A[WeaponGripAttach]
    P[WeaponSetPlayer]
  end
  bundle --> A
  def --> A
  G --> A
  bundle --> P
  def --> P
```

| Concern | Owner |
|---------|--------|
| Rest pose position in hand | `Grip` / `Pivotbone` + Motor6D C0/C1 + optional `tuning` |
| Which hand / head / leg | Equipment def |
| Swing path | Character set (`Special/SetN/Char`) |
| Extra blade motion | Weapon set (`Special/SetN/Weapon`) |
| Attach-only gear | Mesh + `Grip`; no `Special/` |

---

## 9. Verification checklist (Studio)

1. Character in bind pose; equip — rest pose correct (`snapMode` logged).
2. Pure mesh: no `Special/` — attach only message; no false warnings.
3. Rigged: `Special/Set1` — Char + Weapon lengths > 0; motion synced.
4. Swap `GRIP_TUNING` / def tuning — orientation tweak without re-export.
5. Respawn — no orphan Motor6D or `EquippedWeapon` left behind.
6. (Future) Dual bundle — both hands attached; one Char + two Weapon tracks.

---

## 10. See also

- [[Feature/CoreLog/Equipment/Gripping-System]] — formal grip contract (source of truth; synced with this study)
- [[Feature/CoreLog/Equipment/README]] — equipment CoreLog index
- [[Sketch/Animation/Challenge]] — Motor6D / orientation challenge notes
- [[Sketch/Animation/Template animation]] — grip vs swing responsibility
- [[Sketch/Animation/SnapSwordToLeftHand-CommandBar]] — reference snap command bar
- `src/shared/equipment/` — implemented shared modules

---

## Appendix — module API quick reference

### `WeaponGripAttach`

- `resolveSnapAnchor(weapon)` → `pivotBone` | `gripAttachment`
- `attach(char, weapon, profile)` → `{ ok, snapMode }`
- `isWeaponModel(model)` → bundle discovery

### `WeaponSpecialContract`

- `SPECIAL_FOLDER_NAME = "Special"`
- `MAX_SET_INDEX = 24`
- `scanSets(weapon)` / `getSetPair(weapon, index)` / `hasSets(weapon)`

### `WeaponSetPlayer`

- `playSet(char, weapon, setIndex, options?)`
- `logSetCatalog(weapon)` — friendly when no sets

### `GripContract`

- `PROFILES.handRight` / `handLeft`
- `PIVOT_BONE_NAME`, `WEAPON_GRIP_NAME`
