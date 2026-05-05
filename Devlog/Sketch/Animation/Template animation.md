---
title: "Template animation — reference points, grip, and orientation"
date: 2026-05-05
feature_area: sketch
doc_type: design
status: active
tags:
  - devlog/sketch
  - sketch/animation
  - alignWeapon
packages: []
related:
  - "[[Sketch/Animation/Challenge]]"
  - "[[Feature/README]]"
  - "[[Sketch/README]]"
---

# Template animation

> **Principle:** any reusable template needs **stable reference points** in both **character** and **weapon** space. Everything else (Motor6D, R15 mapping, `Animation` assets) hangs off those points.

---

## 1. Solid reference — character

- Spawn / export the character in a **known rest pose** (e.g. **A-pose** or **T-pose** at a fixed origin, often `0,0,0` in your DCC or a defined **Studs** root in Roblox).  
- That pose is the **contract** for: hand bone rotation, shoulder line, and where you expect the **grip** to sit when the rig is “idle”.

---

## 2. Solid reference — weapon

- Define a **grip** point: hilt / handle position and **forward** (blade / barrel direction) in the weapon’s **local** space.  
- In Roblox this is often an **Attachment** on the tool/mesh, or a small **grip part** you parent to; in Blender it is the bone or empty you weight to.

---

## 3. Runtime workflow (typical)

1. **Parent** the weapon to the hand (or mount bone) via **Motor6D** (or `Motor6D` + `Weld` pattern you standardize on).  
2. **Tweak rotation** in Studio (or in the DCC before export) until the default pose **looks** right with your idle animation.  
3. **Translation** (grip position on the handle) is usually fixed by the **grip handler** / **C0–C1** setup. **Orientation** in *idle* is part of that same setup; **swing** orientation is mostly **animation** + rig.

> You already use a **grip handler** to solve most **translation**; the open design question is how much **orientation** you also push into that layer vs into **keyframes** (see below).

---

## 4. Can the grip handler also “solve” orientation?

**Yes, partially — with a clear split of responsibility:**

| Concern | Good home |
|--------|------------|
| **Rest-pose** weapon aim (how the sword sits in the hand when standing) | **Grip CFrame** / Motor6D **C0** (and matching DCC rest pose). |
| **Swing / combat** aim (per-frame blade path) | **Animation** (R15 + optional **secondary weapon bone** in the template, `#alignWeapon` idea on your canvas). |
| **Per-weapon mesh variation** (long hilt vs short) | **Per-asset** grip offset, still one code path. |
| **Procedural** “always point at target” | Separate **aim/align** layer — not the same as static grip. |

So: the **grip handler** *should* define a **correct default orientation in rest** (same as it defines position). It does **not** replace full **combat motion**; that stays in **animation** (and optional **extra bone** for weapon-only motion). If you try to fix **every** frame’s orientation only in code, you fight the animator and add latency; hybrid is normal.

---

## 5. Template idea (from your canvas)

- Build **template animations** that include a **secondary “weapon” animation track** (extra influencable bone) when you need **weapon-leading** motion without over-rotating the arm.  
- Keep **Motor6D** and DCC **in sync** (same rest orientation) or keys will look “off” in Studio.  
- **Plugin as bridge:** using a **Roblox/DCC plugin** to round-trip can be more reliable than “default import-only” if your team standardizes on it (document which plugin in your pipeline doc when you pick one).

---

## 6. Tag

`#alignWeapon` — use this tag in the vault to find notes about **aligning weapon aim** (grip + animation + optional procedural pass).

---

## See also

- **`[[Sketch/Animation/Challenge]]`** — ordered challenge: Motor6D, grip, snap, facing.  
- **Canvas:** **`Sketch/Animation/Animation Weapon Handle.canvas`**
