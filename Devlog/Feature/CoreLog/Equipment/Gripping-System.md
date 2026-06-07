---
title: "Gripping System — attach, snap, and animation sync"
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
  - alignWeapon
packages:
  - janitor
related:
  - "[[Feature/CoreLog/Equipment/README]]"
  - "[[Feature/CoreLog/Equipment/Custom-Equipment-Pipeline-Study]]"
  - "[[Feature/CoreLog/Game-Design#7) Equipment Progression (Staff/Hat/Cloak)]]"
  - "[[Feature/CoreLog/Upgrade-System]]"
  - "[[Feature/CoreLog/Asset-Manager-Spec]]"
  - "[[Sketch/Animation/Template animation]]"
  - "[[Sketch/Animation/Challenge]]"
  - "[[Sketch/Animation/Sword-Model-Axes-Spec]]"
  - "[[Sketch/Animation/SnapSwordToLeftHand-CommandBar]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
---

> [!abstract] Purpose
> Custom equipment **does not** use Roblox default `Tool` parenting. Gear attaches via **Motor6D** (or future mount profiles), a **grip contract** (`Pivotbone` or weapon **`Grip`** attachment), and optional **`Special/SetN`** animation folders. This doc is the CoreLog **source of truth** for contracts and runtime layout. Implementation log and Q&A: [[Feature/CoreLog/Equipment/Custom-Equipment-Pipeline-Study]].

# Gripping System — attach, snap, and animation sync

**Out of scope here:** full equipment stat progression (see [[Feature/CoreLog/Game-Design#7) Equipment Progression (Staff/Hat/Cloak)]] and [[Feature/CoreLog/Upgrade-System]]). **In scope:** model rig, snap pivot, hand joint, animation layering, per-weapon offsets, bundle vs def responsibilities.

---

## 1. Goals

| Goal | Meaning |
|------|---------|
| **No default Tool equip** | Runtime spawns gear and attaches to `RightHand` / `LeftHand` (or future mount profiles) via central script — **never** per-bundle scripts. |
| **Stable snap point** | Rigged: **`Pivotbone`**. Pure mesh: weapon **`Grip`** attachment at the hold point. |
| **Optional animation sets** | **`Special/Set1..Set24`** on bundle (sparse OK; folder may be absent → attach only). |
| **Appointment in data** | **Equipment def** decides slot (right hand, left, dual, head, legging); bundle is geometry only. |
| **Blender ↔ Studio parity** | Bind pose and grip axes match so exported keys look the same in both tools. |
| **Optional weapon layer** | **`WeaponBone`** / `Special/SetN/Weapon` carries extra blade motion when the arm alone is not enough. |

---

## 2. Vocabulary

| Term | Role |
|------|------|
| **Pivotbone** | Rigged weapon snap bone at the hilt. Motor6D joints the **handle BasePart**; C0/C1 place the joint at the pivot (bones cannot be Part1). |
| **WeaponBone / WeaponRig** | Child of pivot; weapon-only animation keys (Model B). |
| **Grip** | Roblox `Attachment` on the weapon mesh at the hold point — **required for pure mesh** gear; same logical point as Pivotbone on rigged assets. |
| **Hand grip** | R15 `RightGripAttachment` / `LeftGripAttachment` (or project mount attachments). |
| **Special/** | Optional folder of animation **sets** (`Set1` … `Set24`). Not combat skill ids. |
| **SetN** | One animation set (idle, run, slash, emote, …): **`Char`** + **`Weapon`** `Animation` instances. |
| **Grip handler** | Central code (`WeaponGripAttach`) — snap + Motor6D C0/C1. |
| **Grip offset / tuning** | Per-weapon `CFrame` tweak in equipment def — not a new animation. |

---

## 3. Weapon model contract (authoring)

Two **weapon kinds**. Pick one per asset (or per child model in a dual bundle).

### 3.1 Rigged weapon (skinned + optional Special)

For swords, axes, dual-blade rigs — shared bone template across swappable meshes.

```text
WeaponModel (Model)
  MeshPart …
    Pivotbone (Bone)
      WeaponRig …
  AnimationController          (+ Animator created at runtime if missing)
  Special/                     optional
    Set1/
      Char     (Animation)     → R15 Humanoid publish
      Weapon   (Animation)     → weapon bone rig publish
    Set3/                      sparse OK
    …
    Set24/                     hard cap
```

**Rules**

1. **One bind pose** project-wide (A-pose or T-pose) — same in Blender and Studio.
2. **Katana-style axes** (when applicable): [[Sketch/Animation/Sword-Model-Axes-Spec]].
3. **Do not** rename `Pivotbone` / weapon bone template per asset; only mesh and materials change.
4. **Skinned snap:** prefer `Pivotbone.WorldCFrame` for offset math — `Transform = 0` can still look wrong visually (see §10).
5. **`Special/`** may be missing or empty → equip is attach-only with no animation warning.

### 3.2 Pure mesh weapon (static — hat, staff, attach-only)

No bones, usually no `Special/`.

```text
WeaponModel (Model)
  MeshPart
    Grip (Attachment)          at hilt / brim / mount point
```

**Rules**

1. **`Grip`** parented to the MeshPart that becomes Motor6D **Part1**.
2. No `Pivotbone` required.
3. Snap: weapon `Grip` ↔ hand (or future head/leg) mount attachment.

### 3.3 Dual weapon bundle (one equip item) — designed, not fully coded

```text
DualBundle (Model)
  RightBlade (Model)             each child = §3.1 or §3.2
  LeftBlade (Model)
```

Equipment def maps `childName` → mount profile (`handRight`, `handLeft`). Central code attaches each child; plays **Char once** + **Weapon on both** for the same `SetN`.

### 3.4 What lives in bundle vs equipment def

| Layer | Owns |
|-------|------|
| **Bundle** | Mesh, `Grip` / `Pivotbone`, optional `Special/`. |
| **Equipment def** | Slot, mount profile(s), per-item `tuning`, dual child names. |
| **GripContract / MountContract** | R15 part + attachment + motor names per profile. |
| **Central attach code** | Always runs snap + Motor6D — never scripts inside the bundle. |

Optional bundle **Attributes** (`SuggestedMount`, etc.) = Studio import hints only — **not** production source of truth.

### Authoring checklist (short)

1. Orient mesh to project axis table ([[Sketch/Animation/Sword-Model-Axes-Spec]]).
2. Place **Grip** or **Pivotbone** at the hold point; axes match rest pose in hand.
3. For rigged + Model B: publish **two** animations per set (Char from R15, Weapon from weapon rig).
4. Store per-weapon **tuning** in equipment def after first successful snap (see §6).

---

## 4. Runtime attach (grip handler)

High-level equip flow:

```mermaid
flowchart LR
  A[Equip request] --> B[Load / clone bundle]
  B --> C[Resolve snap: Pivotbone or Grip]
  C --> D[Snap to mount attachment]
  D --> E[Motor6D on mount part]
  E --> F[Optional: play Special/SetN]
  F --> G[Unequip: destroy motor + model]
```

### Implemented (sketch)

| Module | Path | Role |
|--------|------|------|
| `GripContract` | `src/shared/equipment/` | `handRight` / `handLeft` profiles; `Pivotbone`, `Grip` names. |
| `WeaponGripAttach` | `src/shared/equipment/` | `resolveSnapAnchor` → `pivotBone` \| `gripAttachment`; `attach()`. |
| `WeaponSpecialContract` | `src/shared/equipment/` | Scan `Special/Set1..Set24`. |
| `WeaponSetPlayer` | `src/shared/equipment/` | Play set index; Char + Weapon tracks. |

Prototype: `Devlog/Sketch/Animation/LeftHandSword-L-Key-Test.*` — see [[Feature/CoreLog/Equipment/Custom-Equipment-Pipeline-Study]].

### Snap modes

| Mode | When | Offset source |
|------|------|----------------|
| `pivotBone` | Rigged mesh | `handle.CFrame:ToObjectSpace(pivot.WorldCFrame)` (fallback: `pivot.Transform`) |
| `gripAttachment` | Pure mesh | `handle.CFrame:ToObjectSpace(weaponGrip.WorldCFrame)` |

Motor6D: **Part0** = character mount part (e.g. hand); **Part1** = weapon handle BasePart. **Never** Part1 = Bone.

### Snap math (conceptual)

```lua
local jointWorld = handAttach.WorldCFrame * tuning
handle.CFrame = jointWorld * snapOffset:Inverse()

motor.Part0 = hand
motor.Part1 = handle
motor.C0 = hand.CFrame:ToObjectSpace(jointWorld)
motor.C1 = handle.CFrame:ToObjectSpace(jointWorld)
```

Reference: [[Sketch/Animation/SnapSwordToLeftHand-CommandBar]]; implementation: `WeaponGripAttach.luau`.

### Responsibility split

| Concern | Owner |
|---------|--------|
| Rest-pose position/orientation | `Grip` / `Pivotbone` + Motor6D C0/C1 + def `tuning` |
| Which hand / head / leg | Equipment def |
| Swing path | `Special/SetN/Char` (or shared character anim style) |
| Extra blade motion | `Special/SetN/Weapon` (Model B) |
| Attach-only gear | Mesh + `Grip`; no `Special/` |

---

## 5. Animation sync — Blender to Studio

### 5.1 Bundle sets (`Special/SetN`) — preferred for swappable weapons

Each **Set** is one logical motion (idle, run, slash, emote):

| Child | Target | Publish from |
|-------|--------|--------------|
| `Char` | Humanoid Animator | R15 character rig |
| `Weapon` | weapon `AnimationController` | Weapon bone rig |

- **Cap:** `Set1` … `Set24`; sparse folders OK.
- **Missing `Special/`:** attach only — no error.
- **Play:** same set index on Char + Weapon; same fade (see Model B below).
- **Do not** use KeyframeSequence in bundle — publish `Animation` with `AnimationId`.

### 5.2 Model A — Hand drives weapon (default)

**Use when:** blade follows hand; Char set only or Char-heavy sets.

| Blender | Studio |
|---------|--------|
| Parent weapon to **hand bone** | Motor6D: hand → weapon |
| Keyframe **character** bones only | Play `SetN/Char` (weapon follows via motor) |

### 5.3 Model B — Character + weapon bone layer

**Use when:** slash needs motion the arm cannot sell.

| Blender | Studio |
|---------|--------|
| `Hand → Pivotbone → WeaponRig` | Same hierarchy |
| Character + weapon bone keys | `SetN/Char` + `SetN/Weapon` same frame |

```lua
charTrack:Play(0.1)
weaponTrack:Play(0.1)
```

> [!warning] Dual-track requirement
> Identical bone template across swappable weapons in that style. Char and Weapon must be **different** published rigs (same `AnimationId` on both = broken).

### 5.4 Dual wield playback (planned)

One **Char** track + **Weapon** track per blade (`RightBlade`, `LeftBlade`) for the same `SetN`.

### Animation markers (gameplay)

Put combat events on the **character** track when possible: `Hit`, `TrailStart`, `CanCombo`, etc.

### Legacy: anim ids on equipment def

Older shape (`assetBundle.anims.slash`, `animStyle`) may remain for gear without bundle folders. New weapon line should prefer **`Special/SetN`** on the model.

---

## 6. Data shape (equipment def)

Grip and mount data live on the **equipment entity def** (alongside `assetBundle` from [[Feature/CoreLog/Asset-Manager-Spec]]).

### Single one-hand item

```lua
return {
  id = "gear_staff_t1",
  slot = "handRight",                       -- game slot
  assetBundle = { model = "rbxassetid://…" },
  mount = {
    mode = "single",
    profile = "handRight",                  -- GripContract profile
    tuning = CFrame.new(0, 0, 0),
  },
}
```

### Dual sword (one bundle id)

```lua
return {
  id = "gear_dual_katana_t1",
  slot = "dualHand",
  assetBundle = { model = "rbxassetid://…" },
  mount = {
    mode = "dual",
    parts = {
      { childName = "RightBlade", profile = "handRight", gripName = "Grip", tuning = CFrame.new() },
      { childName = "LeftBlade", profile = "handLeft", gripName = "Grip", tuning = CFrame.new() },
    },
  },
}
```

### Future mounts (planned)

`head`, `legLeft`, `legRight`, `back` — same pattern: def appoints profile; `MountContract` maps to R15 parts (not yet implemented).

| Field | Purpose |
|-------|---------|
| `slot` | Game/inventory slot |
| `mount.profile` / `mount.parts` | Where on the character |
| `mount.tuning` | Per-weapon orientation / offset |
| `assetBundle.model` | Parent bundle id (single or dual container) |

**Do not** author a unique slash animation per cosmetic tier — mesh + tuning change; reuse sets.

---

## 7. Code layout

### Implemented (sketch — `src/shared/equipment/`)

| Module | Status |
|--------|--------|
| `GripContract.luau` | Done — hand profiles |
| `WeaponGripAttach.luau` | Done — single-weapon attach |
| `WeaponSpecialContract.luau` | Done — `Special/` scan |
| `WeaponSetPlayer.luau` | Done — single-weapon set play |

### Not yet implemented

```text
src/shared/equipment/
  MountContract.luau           -- head, leg, dual orchestration
  EquipmentMount.luau          -- attachFromDef, attachDual

src/server/equipment/
  EquipmentService.luau        -- authoritative equip state

src/client/equipment/
  GripAttachClient.luau        -- optional client-side visuals
  EquipmentAnimClient.luau
```

Use **Janitor** per character equip in production — see `[[Tooling/package-docs/janitor]]`.

---

## 8. Integration with other systems

| System | How gripping connects |
|--------|------------------------|
| **Asset Manager** | `assetBundle.model` loaded before equip; load gates for visible gear |
| **Upgrade / Game design** | Staff/Hat/Cloak slots; gripping = how mesh appears on summoner |
| **Battle / skills** | Combat skills reference set index or anim style; markers on Char track |
| **Sketch pipeline** | L-key test in `Devlog/Sketch/Animation/` until `EquipmentService` ships |

---

## 9. Verification order (Studio)

1. Equip in bind pose — rest pose correct; log shows `snapMode`.
2. Pure mesh without `Special/` — attach only; no false warnings.
3. Rigged `Special/Set1` — Char + Weapon track lengths > 0; motion synced.
4. Swap def `tuning` — orientation fix without re-export.
5. Respawn / unequip — no orphan Motor6D or equipped models.
6. (Future) Dual bundle — both hands; one Char + two Weapon tracks.

---

## 10. Failure modes

| Symptom | Likely cause | Fix |
|---------|----------------|-----|
| Weapon twisted 90° at rest | Part axes / Grip basis ≠ DCC | Re-author axes; re-snap ([[Sketch/Animation/Sword-Model-Axes-Spec]]) |
| Snap math OK but mesh wrong | Skinned: `Transform = 0` but `WorldCFrame` offset | Use WorldCFrame snap; or mesh origin at hilt in Blender |
| Motor6D fails on bone | Part1 must be BasePart | Joint handle; C0/C1 at grip |
| `Char` length 0 | Char anim from weapon rig | Re-publish from R15 Humanoid |
| `Weapon` length 0 | Same id as Char; missing Animator | Two publishes; runtime adds Animator if needed |
| Weapon drops on spam equip | Motor6D after physics | Anchor until motor; equipping flag |
| Swap breaks slash | Bone rest or names changed | Enforce §3.1 template |
| Hand and blade out of phase | Dual tracks mismatch | Match clips; same start frame |
| KeyframeSequence in bundle | Not runtime-playable | Publish Animation with AnimationId |

---

## 11. Open questions

- [ ] **Left vs right hand** standard per slot — document in equipment slot table.
- [ ] **Live snap vs baked tuning** on defs — always compute vs bake after first snap?
- [ ] **DCC export plugin** — pick one Blender bridge and link here.
- [ ] **Model B** default for staff line or only large melee?
- [ ] **Production attach** on client vs server — server authority on item id only?

---

## See also

- [[Feature/CoreLog/Equipment/Custom-Equipment-Pipeline-Study]] — implementation log, Studio lessons, not-done checklist
- [[Feature/CoreLog/Equipment/README]] — equipment CoreLog index
- [[Sketch/Animation/Challenge]] — Motor6D / grip / orientation challenge
- [[Sketch/Animation/Template animation]] — grip vs swing responsibility
- [[Sketch/Animation/Animation Weapon Handle.canvas]] — visual pipeline graph
- [[Feature/CoreLog/Asset-Manager-Spec]] — `assetBundle` and load gates
