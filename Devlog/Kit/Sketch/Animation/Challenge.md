---
title: "Animation challenge — weapon Motor6D and sword orientation"
date: 2026-05-05
feature_area: sketch
doc_type: investigation
status: active
tags:
  - devlog/sketch
  - sketch/animation
  - weapon/motor6d
packages: []
related:
  - "[[Sketch/Animation/Template animation]]"
  - "[[Feature/README]]"
  - "[[Sketch/README]]"
---

# Challenge — weapon rig ↔ animation

Rough notes refined into a single challenge statement you can execute against in Studio or Blender.

---

## Goal

Ship a **repeatable pipeline**: character rig + weapon **Motor6D**, consistent **grip** on the hand bone, and **sword orientation** that stays believable across swings without fighting the animator every frame.

---

## Technical pillars

### 1. Motor6D setup

- Weapon **Part/Accessory** is driven by a **Motor6D** (or equivalent) to the hand (or a **grip** attachment / lower arm).
- **C0 / C1** must match what you export from Blender / Moon — wrong offsets = animation looks “twisted” or out of phase with the body.

### 2. Sword orientation (three layers)

| Layer | What it does |
|--------|----------------|
| **Grip (attach)** | Puts the weapon on the hand: **translation** from hand to hilt, base **rotation** at rest. |
| **Animation** | Keyframes on arm/torso + optional **weapon bones** (secondary layer). |
| **Snap / IK glue** | Short-lived corrections so big swings still meet targets (only where needed). |

### 3. Grip vs snap logic

- **Grip**: stable definition of “where the sword sits in the hand” (often one reference pose: **A-pose or T-pose** at origin).
- **Snap logic**: anything that **re-aligns** weapon vs hand **when equip changes**, **model swaps**, or **state transitions** (not every frame unless you intend procedural combat).

**Facing the sword:** decide whether **blade forward** is enforced by:

- rig/rest pose + Motor6D alone, or  
- a small **align step** (e.g. `align` tag / secondary bone) for stylized cuts.

---

## Checklist (order of operations)

1. **Character** at a known rest pose, origin clear (**A/T-pose** at `0,0,0` or your project convention).  
2. **Weapon** solid **grip** point (attachment or bone) — same point you use in DCC.  
3. **Motor6D** values verified against DCC (see `Template animation` note).  
4. **Play animation** + confirm **no drift**; only then add **extra** snap/align if something still looks wrong.

---

## Open questions (carry to next design pass)

- How much of **orientation** is owned by **grip CFrame** vs **animation keys** vs a **dedicated align** system?  
- Do you need a **secondary weapon animation bone** in the template (extra layer) for all weapons, or only for large swords / two-handers?

---

## See also

- **`[[Sketch/Animation/Template animation]]`** — reference points, parent-to-hand, orientation question.  
- **Canvas:** **`Sketch/Animation/Animation Weapon Handle.canvas`** — same flow as a graph.

