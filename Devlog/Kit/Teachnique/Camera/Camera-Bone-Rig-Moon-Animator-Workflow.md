---
title: "Camera workflow — bone rig + Moon Animator (project standard)"
date: 2026-06-04
doc_type: technique
status: active
tags:
  - technique/camera
  - technique/animation
  - blender/roblox-ex
  - moon-animator
aliases:
  - Camera pipeline
  - Camera bone rig workflow
related:
  - "[[Feature/CoreLog/Equipment/Gripping-System]]"
  - "[[Feature/CoreLog/Equipment/Custom-Equipment-Pipeline-Study]]"
  - "[[Teachnique/Orientation Synchronization Roblox-Blender]]"
  - "[[Teachnique/Camera/Camera]]"
  - "[[Sketch/Camera.canvas]]"
  - "[[Sketch/Camera/Calib-Camera-Base-Look-Target-Edit]]"
  - "[[Diary/2026-06-04]]"
---

> [!abstract] Project decision (locked)
> **Camera motion uses a bone rig authored and exported the same way as the weapon grip pipeline** — not a separate invention. After Blender → Roblox import, **Moon Animator** is the in-Studio **preview and brush-up** tool (like a package preview pass). **This workflow is verified working** on this project.

# Camera workflow — bone rig + Moon Animator

## 1. One sentence

Animate a **camera rig** in Blender with **bones** (same discipline as **Pivotbone / WeaponRig** on gear), export with the **same Roblox EX profile** as weapons, bridge into Studio, then **preview and fine-tune in Moon Animator** before cutscene code reads the rig.

---

## 2. Why this matches weapon grip (not a parallel system)

| Layer | Weapon grip ([[Feature/CoreLog/Equipment/Gripping-System]]) | Camera (this project) |
|-------|--------------------------------------------------------------|-------------------------|
| **Authoring rig** | `Pivotbone` → `WeaponRig` bones in Blender | Camera rig bones (project template; same naming/rest rules as weapon study) |
| **Rest pose** | One bind pose; **Apply Transforms** before anim | Same — [[Teachnique/Orientation Synchronization Roblox-Blender]] |
| **Export** | Roblox EX / saved export profile | **Identical profile** — do not maintain a second export preset |
| **Studio asset** | `Animation` on weapon `AnimationController` | `Animation` / KeyframeSequence on **camera rig** `AnimationController` |
| **Runtime read** | Motor6D + optional `Special/SetN` tracks | Scriptable `CurrentCamera` driven from rig transform (marker bone / part on chain) |
| **Parity check** | Blender frame ≈ Studio frame in Play | Same — validate in **Play**, not Move-tool gizmos |

> [!tip] Do not reinvent
> If Moon Animator + community docs already describe Blender → camera in Roblox, **adopt that bridge** and only document **project-specific** rig names, offsets, and FOV sidecar. See [[Diary/2026-06-04]].

---

## 3. Pipeline (end-to-end)

```mermaid
flowchart LR
  BL[Blender — bone rig anim]
  EX[Roblox EX export]
  ST[Roblox Studio import]
  MA[Moon Animator preview / tune]
  RT[Runtime cutscene script]

  BL --> EX --> ST --> MA --> RT
```

| Step | Tool | What you do |
|------|------|-------------|
| **A. Author** | Blender | Animate **armature** on the camera rig (same workflow as weapon handle study). Rest pose locked; orientation sync applied. |
| **B. Export** | Roblox Blender tools (Roblox EX profile) | Export animation → Studio-ready keys on rig bones/parts — **same path as weapon** ([[Feature/CoreLog/Equipment/Gripping-System#5. Animation sync — Blender to Studio]]). |
| **C. Import** | Roblox Studio | Rig model + animation land in workspace / `AnimSaves` / published `Animation` — same hygiene as weapon bundles. |
| **D. Preview & brush-up** | **Moon Animator** | Scrub timeline, fix timing, ease, small pose fixes **inside Roblox** after the bridge. Treat it like **package preview + polish**, not the source of truth for first authoring. |
| **E. Ship** | Game code | While track plays: read rig marker → set `CurrentCamera` (`Scriptable`). FOV = separate channel if needed (module / table — not on bone keys). |

**Status:** steps **A–D** are **working now** on this project. Step **E** follows the same pattern as [[Sketch/Camera.canvas]] playback notes.

---

## 4. Moon Animator — role in this project

Moon Animator is **not** a replacement for Blender authoring. It is the **Roblox-side workshop** after import:

| Role | Meaning |
|------|---------|
| **Preview** | See the bridged clip on the real rig in Studio — closer to shipping than Blender viewport alone. |
| **Brush-up** | Nudge keys, spacing, and small corrections without round-tripping Blender for every tweak. |
| **Parity pass** | Catch export/rest-pose issues early (same class of fixes as weapon C0/C1 and Moon timing notes in [[Sketch/Animation/Challenge]]). |

Think of it as: **Blender = primary animation** → **export = bridge** → **Moon Animator = in-engine preview & fine-tune** (similar to how you’d preview a Wally package in Studio before wiring gameplay).

> [!note] Old sketch note superseded
> [[Sketch/Camera.canvas]] once had “Previewer like Moon animator wont work” — that is **obsolete**. Moon Animator preview **does** work with this bone-rig + export path.

---

## 5. Rig & channels (project contract)

### 5.1 Pose channel (primary) — bone rig

- Rig is a **Model** with **AnimationController** (mirror weapon bundle layout).
- Motion lives on **bones** exported like **WeaponRig** keys — not hand-keying `Camera` instance in Studio.
- Runtime maps rig marker → `CurrentCamera.CFrame` (`Scriptable`). Use calib scripts in Play when debugging axis ([[Sketch/Camera/Calib-Camera-Base-Look-Target-Edit]]).

### 5.2 FOV channel (secondary)

- `Camera.FieldOfView` is **not** stored on the same bone keys as position/rotation.
- Keep FOV in a **small table / ModuleScript** (or community JSON path) synced to frame index — see [[Sketch/Camera.canvas]] channel B.

### 5.3 Axis & scale (shared with weapons)

- Roblox: **Y up**, forward **−Z** on marker parts where applicable.
- Blender: **Z up** → convert via Roblox EX profile.
- **1 Blender unit = 1 stud**.
- Details: [[Teachnique/Orientation Synchronization Roblox-Blender]].

---

## 6. Validation checklist

- [ ] Rest pose matches between Blender import and Studio rig (no surprise twist on frame 0).
- [ ] Export uses **same Roblox EX profile** as weapon pipeline.
- [ ] Clip plays on rig in Studio **before** trusting cutscene code.
- [ ] Moon Animator pass completed for timing / obvious pose pops.
- [ ] Compare one hero frame: Blender render vs Studio Play (FOV matched if comparing framing).
- [ ] Calib arrows (GREEN/RED) in Play if aim feels wrong — do not sign off from edit-mode Front arrow alone.

---

## 7. Community references (bridge onboarding)

Use these when adopting the bridge — do not duplicate their steps in a second internal spec:

| Resource | Link |
|----------|------|
| Tutorial (Blender → Studio camera) | [How to Import Camera Animation from Blender to Roblox Studio](https://www.youtube.com/watch?v=5iZa-Lp_ryU) (ayakaz) |
| Moon Animator hub | [discord.gg/moonanimator](https://discord.gg/moonanimator) — plugins (e.g. cautioned’s), import quirks |

**Where answers live (animation / camera):** YouTube (map) → DevForum/docs (behavior) → Discord/Moon Animator (niche fixes). See [[Diary/2026-06-04#Where Roblox answers actually live (my model)]].

---

## 8. Related vault docs

| Doc | Use |
|-----|-----|
| [[Feature/CoreLog/Equipment/Gripping-System]] | Formal **weapon** bone + `Special/SetN` contract — camera mirrors export discipline |
| [[Feature/CoreLog/Equipment/Custom-Equipment-Pipeline-Study]] | Working attach/anim log — same “bridge then Studio” mindset |
| [[Teachnique/Camera/Camera]] | Earlier proposal (Part `Lens`/`Aim` options) — **superseded for production** by this note |
| [[Sketch/Camera.canvas]] | Visual bridge diagram + FOV sidecar |
| [[Sketch/Camera/Calib-Camera-Base-Look-Target-Edit]] | Edit/Play calib for marker aim |

---

## 9. Summary

| Question | Answer |
|----------|--------|
| Bone or separate Part-only rig? | **Bone rig** — same technique family as weapon grip |
| Where to author motion? | **Blender** (primary) |
| Where to preview / tune after import? | **Moon Animator** in Studio |
| Export profile? | **Same Roblox EX profile as weapons** |
| Working today? | **Yes** — bridge + Moon Animator pass |
