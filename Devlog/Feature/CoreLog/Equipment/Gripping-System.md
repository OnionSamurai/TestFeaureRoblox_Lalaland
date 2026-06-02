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
  - alignWeapon
packages:
  - janitor
related:
  - "[[Feature/CoreLog/Equipment/README]]"
  - "[[Feature/CoreLog/Game-Design#7) Equipment Progression (Staff/Hat/Cloak)]]"
  - "[[Feature/CoreLog/Upgrade-System]]"
  - "[[Feature/CoreLog/Asset-Manager-Spec]]"
  - "[[Sketch/Animation/Template animation]]"
  - "[[Sketch/Animation/Challenge]]"
  - "[[Sketch/Animation/Sword-Model-Axes-Spec]]"
  - "[[Sketch/Animation/SnapSwordToLeftHand-CommandBar]]"
  - "[[Tooling/docs/PACKAGES_OVERVIEW]]"
---

> [!abstract] Purpose
> Custom equipment **does not** use Roblox default `Tool` parenting. Weapons attach to the character hand via a **grip contract** (`PivotBone` / `Grip`), **Motor6D**, and shared combat animations. This doc is the CoreLog source of truth for **how gripping works** and how **Blender swings** stay in sync when equipment is **swappable**.

# Gripping System — attach, snap, and animation sync

**Out of scope here:** full equipment stat progression (see [[Feature/CoreLog/Game-Design#7) Equipment Progression (Staff/Hat/Cloak)]] and [[Feature/CoreLog/Upgrade-System]]). **In scope:** model rig, snap pivot, hand joint, animation layering, and per-weapon offsets.

---

## 1. Goals

| Goal | Meaning |
|------|---------|
| **No default Tool equip** | Runtime spawns gear model and attaches to `RightHand` / `LeftHand` (or mount bone) via script. |
| **Stable snap point** | Every weapon exposes the same logical grip: **`PivotBone`** (DCC) ↔ **`Grip` Attachment** or grip part (Studio). |
| **Reusable combat anims** | One slash (per style) plays on every weapon of that style; mesh swap does **not** require new slash assets. |
| **Blender ↔ Studio parity** | Bind pose and grip axes match so exported keys look the same in both tools. |
| **Optional weapon layer** | **`WeaponBone`** carries extra blade motion when the arm alone is not enough. |

---

## 2. Vocabulary

| Term | Role |
|------|------|
| **PivotBone** | Authoring snap pivot at the hilt; aligns to the character hand grip target. Becomes Motor6D **`Part1`** root (or the part that owns grip). |
| **WeaponBone** | Child of pivot; receives **weapon-only** animation keys (Model B). Mesh is weighted or parented under it. |
| **Grip** | Roblox `Attachment` on the weapon (or pivot part) at the same point as **PivotBone** in Blender. |
| **Hand grip** | R15 `RightGripAttachment` / `LeftGripAttachment` on the hand (or project-standard mount). |
| **Grip handler** | Runtime code that snaps weapon to hand and writes **Motor6D `C0` / `C1`** from the aligned pose. |
| **Grip offset** | Per-weapon `C1` (or stored `CFrame`) for hilt length / slight twist; **not** a new slash animation. |

---

## 3. Weapon model contract (authoring)

Every swappable weapon **must** share the same skeleton names and rest bind pose.

```text
WeaponModel (Model)
  PrimaryPart / Root          -- optional; often pivot part
  PivotBonePart               -- snap root; Motor6D Part1
    WeaponBonePart            -- animated sub-root (Model B)
      MeshParts…
  Attachments/
    Grip                      -- same location/basis as PivotBone
```

**Rules**

1. **One bind pose** project-wide (A-pose or T-pose) — same in Blender and Studio.
2. **Katana-style axes** (when applicable): follow [[Sketch/Animation/Sword-Model-Axes-Spec]] so `Grip`, `C1`, and DCC export agree.
3. **Do not** rename `PivotBone` / `WeaponBone` per asset; only mesh and materials change.
4. After mesh edits, re-snap and verify Motor6D (Studio: [[Sketch/Animation/SnapSwordToLeftHand-CommandBar]] or DCC plugin).

### Authoring checklist (short)

1. Orient mesh to project axis table ([[Sketch/Animation/Sword-Model-Axes-Spec]]).
2. Place **Grip** at the hilt; attachment `Axis` / `SecondaryAxis` match hand hold in rest pose.
3. In Blender, parent weapon root to **hand bone** for preview; export using the same rest pose as Studio.
4. Store per-weapon **grip offset** in equipment def after first successful snap (see §6).

---

## 4. Runtime attach (grip handler)

High-level equip flow:

```mermaid
flowchart LR
  A[Equip request] --> B[Spawn weapon model]
  B --> C[Snap PivotBone/Grip to hand attachment]
  C --> D[Create or update Motor6D on hand]
  D --> E[Apply per-weapon grip offset if any]
  E --> F[Idle / combat animations]
  F --> G[Unequip: destroy motor + model]
```

### Snap math (conceptual)

Align weapon grip to hand grip in world space, then solve joint offsets:

```lua
-- jointWorld = where hand and weapon grips meet
local jointWorld = handAttach.WorldCFrame
sword.CFrame = jointWorld * grip.CFrame:Inverse()
-- optional: local twist around part Y (see SnapSword script)

local c0 = hand.CFrame:ToObjectSpace(jointWorld)
local c1 = sword.CFrame:ToObjectSpace(jointWorld)
motor.Part0 = hand
motor.Part1 = sword
motor.C0 = c0
motor.C1 = c1
motor.Transform = CFrame.new()
```

Reference implementation: [[Sketch/Animation/SnapSwordToLeftHand-CommandBar]].

### Responsibility split

| Concern | Owner |
|---------|--------|
| Rest-pose position/orientation in hand | **Grip** + Motor6D **`C0` / `C1`** (and DCC rest pose) |
| Swing / attack path | **Character animation** (R15 arm/hand) |
| Extra blade motion | **WeaponBone** track (Model B only) |
| Longer hilt / different mesh length | **Per-weapon grip offset** on `C1` |
| Aim-at-target / procedural correction | Separate **align** layer — not static grip ([[Sketch/Animation/Template animation]]) |

---

## 5. Animation sync — Blender to Studio

### Model A — Hand drives weapon (default)

**Use when:** swappable swords/staves share one combat style; blade follows the hand.

| Blender | Studio |
|---------|--------|
| Parent weapon root to **hand bone** | `Motor6D`: hand → weapon root |
| Keyframe **character** bones only | Play **one** character `Animation` (slash) |
| Weapon follows hand in viewport | Hand motion drives weapon via Motor6D |

**Swapping weapons:** same character slash ID for all; only change model + grip offset on equip.

### Model B — Character + WeaponBone (optional layer)

**Use when:** slash needs motion the arm cannot sell (lag, twist, oversized arc).

| Blender | Studio |
|---------|--------|
| `Hand → PivotBone → WeaponBone` | Same hierarchy in model |
| Character keys + **WeaponBone** keys (local to pivot) | Two tracks: `Humanoid` Animator + weapon `AnimationController` |
| Preview both in one timeline | `Play()` both at same time; same speed |

```lua
-- same frame, same fade
charTrack:Play(0.1)
weaponTrack:Play(0.1)
```

**Swapping weapons:** weapon slash asset must target the **same** `WeaponBone` rest pose on every mesh.

> [!warning] Dual-track requirement
> If Model B is used, every weapon in that style **must** use the identical bone template. Different rest poses or bone names break sync.

### Animation markers (gameplay)

Put combat events on the **character** track when possible: `Hit`, `TrailStart`, `CanCombo`, etc. Weapon track stays visual unless you duplicate markers deliberately.

---

## 6. Data shape (equipment def)

Grip data lives on the **equipment entity def** (alongside `assetBundle` from [[Feature/CoreLog/Asset-Manager-Spec]]). Example shape:

```lua
-- equipment_staff_t1.luau (conceptual)
return {
    id = "gear_staff_t1",
    slot = "staff",
    assetBundle = {
        model = "rbxassetid://…",
        anims = {
            idle = "rbxassetid://…",
            slash = "rbxassetid://…",           -- character (Model A)
            slashWeapon = nil,                  -- or rbxassetid for Model B
        },
    },
    grip = {
        hand = "RightHand",                     -- or LeftHand
        motorName = "RightWeaponMotor",
        -- baked once from bind-pose snap; optional if snap is always computed live
        c1 = CFrame.new(0, 0, 0),               -- per-weapon offset
        localYawDeg = 0,
    },
    animStyle = "one_hand_slash",               -- shared anim set key
}
```

| Field | Purpose |
|-------|---------|
| `grip.hand` | Which limb owns `Part0` |
| `grip.c1` | Per-weapon hilt/orientation tweak |
| `animStyle` | Maps to shared character (+ optional weapon) animation IDs |
| `anims.slash` / `slashWeapon` | Model A vs Model B |

**Do not** author a unique slash animation per staff tier — only grip offset and mesh change.

---

## 7. Planned code layout (not implemented)

Suggested modules when implementing:

```text
src/shared/equipment/
  EquipmentTypes.luau
  GripContract.luau          -- hand names, bone names, axis notes

src/server/equipment/
  EquipmentService.luau      -- authoritative equip state

src/client/equipment/
  GripAttachClient.luau      -- snap + Motor6D
  EquipmentAnimClient.luau   -- load/play slash, dual-track sync
```

| Layer | Responsibility |
|-------|----------------|
| **Server** | Validate equip, replicate equipped id |
| **Client** | Snap, Motor6D, play animations, VFX from markers |
| **Shared** | Def schema, anim style table, grip constants |

Use **Janitor** per character equip: Motor6D, weapon model, animation tracks, marker connections — see [[Tooling/docs/PACKAGES_OVERVIEW]] / `docs/janitor.md`.

---

## 8. Integration with other systems

| System | How gripping connects |
|--------|------------------------|
| **Asset Manager** | `assetBundle.model` + `anims.*` loaded before equip; `requiredForSpawn`-style gates for visible gear |
| **Upgrade / Game design** | Staff/Hat/Cloak are equipment **slots**; gripping is how **staff mesh** (and future weapons) appears on the summoner |
| **Battle / skills** | Skill defs reference `animStyle` or anim ids; hit windows use character markers |
| **Sketch pipeline** | Prototype scripts and axis spec remain in `Sketch/Animation/` until promoted to `src/` |

---

## 9. Verification order (Studio)

1. Character in **bind pose**; equip weapon with grip handler only — rest pose looks correct.
2. Play **idle** — no drift, no twist.
3. Play **slash** (Model A) — blade path believable; swap second weapon with different `c1` only.
4. If needed, enable Model B — weapon track phase-matched with character track.
5. Respawn / unequip — no orphan Motor6D or models (Janitor / destroy on cleanup).

---

## 10. Failure modes

| Symptom | Likely cause | Fix |
|---------|----------------|-----|
| Weapon twisted 90° at rest | Part axes / Grip basis ≠ DCC | Re-author axes; re-snap ([[Sketch/Animation/Sword-Model-Axes-Spec]]) |
| Good in Blender, wrong in Studio | Different bind pose or R15 vs Blender rig | Align rest pose; re-export |
| Swap breaks slash | New mesh changed bone rest or names | Enforce weapon template §3 |
| Hand and blade out of phase | Dual tracks different length/speed | Match clips; start same frame |
| Tip wrong mid-swing | Only grip tweaked | Add WeaponBone keys (Model B) or fix arm keys |

---

## 11. Open questions

- [ ] **Left vs right hand** standard per slot (staff right, off-hand left?) — document in equipment slot table.
- [ ] **Live snap vs baked `c1`** on defs — bake for perf/consistency or always compute from attachments?
- [ ] **DCC export plugin** — pick one Roblox/Blender bridge and link it here when chosen.
- [ ] **Model B** default for staff line or only large melee weapons?

---

## See also

- [[Feature/CoreLog/Equipment/README]] — equipment CoreLog index
- [[Sketch/Animation/Challenge]] — Motor6D / grip / orientation challenge
- [[Sketch/Animation/Template animation]] — grip vs swing responsibility
- [[Sketch/Animation/Animation Weapon Handle.canvas]] — visual pipeline graph
- [[Feature/CoreLog/Asset-Manager-Spec]] — `assetBundle` and load gates
