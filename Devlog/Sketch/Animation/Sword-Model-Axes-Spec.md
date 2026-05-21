---
title: "Sword model — local axes spec (katana-style)"
date: 2026-05-05
feature_area: sketch
doc_type: spec
status: active
tags:
  - devlog/sketch
  - sketch/animation
  - weapon/model
packages: []
related:
  - "[[Sketch/Animation/Template animation]]"
  - "[[Sketch/Animation/Challenge]]"
  - "[[Sketch/Animation/SnapSwordToLeftHand-CommandBar]]"
---

# Sword model local axes (authoring convention)

Use a **single consistent basis** on the sword `BasePart` / mesh so **Grip**, **Motor6D C1**, and DCC export match. Below is the **project convention** for a **katana-style** blade aligned to Roblox part axes when the part has **zero world rotation** (identity orientation).

## Axes (part local space)

| Direction | Axis | Meaning |
|-----------|------|--------|
| **Cutting edge** | **−X** | Edge “faces” / points along **negative local X** |
| **Back / mune (spine)** | **+X** | Flat back of the blade along **positive local X** |
| **Left** (when looking from back toward edge) | **+Z** | **+Z** is the blade’s **left** side |
| **Right** | **−Z** | **−Z** is the blade’s **right** side |

**Local Y** is then the long axis **through the part pivot** (often up the blade toward the tip when the mesh is oriented that way in the part). Confirm on your asset: if the blade runs along **Y** in Studio, `CFrame.Angles(0, yaw, 0)` is a twist around the blade/stud “up” of the part, not “world up.”

## Why this exists

- **Grip** / **C1** alignment and Studio snap scripts assume the mesh **faces a known direction** in part space; otherwise every weapon needs a custom twist.
- Animation / Blender round-trip is easier when DCC **forward/right/up** is documented to match this table (or you keep an explicit **export rotation** step).

## Authoring checklist

1. Import mesh; orient so **edge → −X**, **back → +X**, **left → +Z**, **right → −Z** (or bake that into the mesh and leave part at identity).
2. Place **Grip** `Attachment` at the handle; axial basis on the attachment (`Axis` / `SecondaryAxis`) should match **how the hand grips** vs this table — usually tuned in rest pose with the rig.
3. After changes, re-run **`SnapSwordToLeftHand-CommandBar`** (or your DCC plugin) and verify **Motor6D C0/C1** still match the bind pose.

## See also

- **`[[Sketch/Animation/SnapSwordToLeftHand-CommandBar]]`** — left-hand snap + local **Y** twist.
- **`[[Sketch/Animation/Template animation]]`** — grip, rest pose, Motor6D contract.
