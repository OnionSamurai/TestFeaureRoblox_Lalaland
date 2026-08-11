---
title: "Camera rig — proposal (Part markers vs bones)"
date: 2026-06-03
doc_type: proposal
status: superseded
related:
  - "[[Teachnique/Camera/Camera-Bone-Rig-Moon-Animator-Workflow]]"
  - "[[Sketch/Camera.canvas]]"
  - "[[Teachnique/Orientation Synchronization Roblox-Blender]]"
  - "[[Sketch/Camera/Calib-Camera-Base-Look-Target-Edit]]"
---

# Camera rig proposal

> [!success] Project standard (2026-06-04)
> **Production workflow:** bone rig **same as weapon grip technique** → Roblox EX export → **Moon Animator** preview/brush-up in Studio. Source of truth: **[[Teachnique/Camera/Camera-Bone-Rig-Moon-Animator-Workflow]]**. This file remains as **exploration notes** (Part `Lens`/`Aim` options) only.

> [!abstract] Decision question (historical)
> Should cutscene camera motion use **bone-driven markers**, or a **baked Part rig** (one marker for position, one for look-at)? **Resolved:** use **bone rig** + Moon Animator pass per workflow doc above.

---

## Problem you hit

When a **bone** drives the mesh, the **Front arrow on a BasePart in Studio** often **does not match** where the rig visually faces.

That is expected in several common setups — not necessarily a math bug:

| Cause | What you see |
|-------|----------------|
| **Marker not on the animated chain** | Bone moves skinned mesh; `Front` Part stays at bind pose → gizmo wrong |
| **Edit vs Play** | Move widget / Front face shows **edit pose**; animation only applies in **Play** |
| **Bone ≠ Part in export** | Blender empties/bones animate; export keys **Motor6D** or other parts — `Front` never receives keys |
| **Axis contract drift** | Mesh faces one way; Part `LookVector` / Front face (−Z) was modeled on a different axis |
| **Single marker overload** | One part tries to mean both “eye position” and “look direction”; easy to misread in Studio |

**Do not use Studio’s part Front arrow as proof** that animation aim is correct. Use **Play mode + debug arrows** (GREEN/RED calib) or screenshot compare with Blender.

---

## Options compared

| Approach | Author in Blender | Runtime in Roblox | Studio gizmo trustworthy? | Fits weapon pipeline? |
|----------|-------------------|-------------------|----------------------------|------------------------|
| **A. Bone drives Front mesh** | Armature + weight or parent | Animation on rig bones | ❌ Often no | ⚠️ Same Motor6D/rest-pose pain as early weapon tests |
| **B. Part rig — single `Front`** | Animate one empty → export as Part keys | `cam.CFrame = Front.CFrame * offset` | ✅ If Part is keyed | ✅ Already on [[Sketch/Camera.canvas]] |
| **C. Part rig — `Lens` + `Aim` (recommended)** | Two empties (eye + look target) | `lookAt(Lens, Aim)` or aim along `(Aim - Lens)` | ✅ Both Parts keyed | ✅ Clear roles; same export as B |
| **D. Baked CFrame JSON (escape hatch)** | Blender native Camera | Script sets `CurrentCamera.CFrame` per frame | N/A | ❌ Bypass rig; use if A/B/C still drift |

---

## Recommendation: **C — dual Part markers (same export idea as weapons)**

> [!note] Not “no bones in Blender”
> **Weapon anim already comes from bones in Blender** → export → Roblox `Animation` keys the rig.
> Camera uses the **same bridge**. Difference: camera markers are **simple Parts** (no skinning), not “pick a random bone-driven mesh face and trust Studio’s Front arrow.”
> You **may** animate with an armature in Blender; export must land on **named Parts** (`Lens`, `Aim`) the script reads — exactly like weapon keys land on **Pivotbone / WeaponRig** bones.

### Rig template (`CameraRig` Model)

```
CameraRig (Model)
├── Root          (optional — whole rig translate)
├── Lens          (BasePart — camera **position**; small neon ball)
└── Aim           (BasePart — point the camera **looks at**; second ball or arrow)
```

**Contract (lock once):**

- **Lens** world position = camera eye (or eye + fixed `lensOffset` in Lens local space).
- **Aim** world position = look target. View direction = `(Aim.Position - Lens.Position).Unit`.
- Optional: keep **Aim** as a child of **Lens** only for convenience in edit — runtime still uses **world positions** so hierarchy doesn’t hide errors.
- **FOV** = separate channel (ModuleScript / JSON). Studio **FOV ≈ 16** ≈ your Blender margin match ([[Teachnique/Camera/Camera#FOV sync note]] below).

### Runtime (cutscene)

```lua
cam.CameraType = Enum.CameraType.Scriptable
local eye = Lens.Position
local target = Aim.Position
cam.CFrame = CFrame.lookAt(eye, target, Root.CFrame.UpVector) -- or rig UpVector
cam.FieldOfView = fovAtFrame(t)
```

**Consistency rule (same lesson as edit calib):** prefer **`part.CFrame` rotation copy** when Lens carries full orientation; use **Lens + Aim** when you want explicit “look at this point” shots ( pans where eye and target move independently).

### Animation source — **same pipeline as weapon, simpler rig**

| Stage | Weapon (what you already do) | Camera (proposed) |
|-------|------------------------------|-------------------|
| **Blender** | Animate **armature** (Pivotbone, WeaponRig, …) | Animate **armature or empties** parented to `Lens` / `Aim` |
| **Export** | Roblox EX → keys on rig **bones / parts** | Same exporter → keys on **`Lens` + `Aim` Parts** (or rig bones if you mirror weapon template 1:1) |
| **Studio** | `Animation` on weapon rig + Motor6D to hand | `Animation` on `CameraRig` + script reads markers |
| **Skinning** | Yes (mesh follows bones) | **No** — markers are only transform handles |

| Stage | Do this |
|-------|---------|
| **Blender** | OK to use bones **if** export targets **`Lens` / `Aim`** (empties constrained to bones, or bones that import as Roblox rig nodes with stable rest pose) |
| **Export** | Same Roblox EX profile as weapons |
| **Studio** | `AnimationController` on rig root; validate marker **CFrame**, not mesh Front arrow |
| **Validate** | Play clip → dot(view, Aim−Lens) ≈ 1; screenshot vs Blender frame |

**What we are avoiding (not “avoid all bones”):**

- Using a **skinned mesh face** or wrong marker as aim — Studio gizmo does not track that.
- Expecting Roblox to read **Blender bone names** without the same rest-pose / import contract weapons already need.
- Camera cutscenes need **exact CFrame**, not mesh deformation.
- Your weapon docs already say: **rest pose + Motor6D parity** or keys look wrong — camera markers hit the same wall faster.

**Bake vs live bone:**  
→ **Bake Part transforms for export.** Bones are an **authoring** tool in Blender, not the Studio source of truth.

---

## When single `Front` is still OK

Keep **one `Front` part** (current canvas plan) when:

- Every shot is “camera glued to marker” (`cam.CFrame = Front.CFrame * lensOffset`).
- You don’t need independent aim point (no orbit-around-subject shots).

Upgrade to **Lens + Aim** when:

- You catch yourself faking aim by rotating `Front` instead of placing a target.
- Blender workflow uses **Track To** constraints (camera → empty).

---

## Validation workflow (replace Front arrow trust)

1. **Edit calib** — `Calib-Camera-Base-Look-Target-Edit.luau` on static `Lens` (Scriptable, part-only CFrame).
2. **Play calib** — GREEN = intended axis, RED = `CurrentCamera` view; FOV from `FIELD_OF_VIEW`.
3. **Frame compare** — same FOV (~16 Studio ↔ Blender), same corner of `CalibCube` on screen.
4. **Never** sign off from Move tool Front face alone on a bone-driven mesh.

---

## Migration from current plan

| Current ([[Sketch/Camera.canvas]]) | Proposed |
|-----------------------------------|----------|
| `Root` + `Front` | `Root` + `Lens` + `Aim` (rename `Front` → `Lens` or keep `Front` as Lens alias) |
| `lookAt(lensPos, lensPos + Front.LookVector)` | `lookAt(Lens.Position, Aim.Position)` |
| Rig anim primary | Unchanged — still KeyframeSequence + FOV sidecar |
| JSON CFrame fallback | Keep if Part export still drifts after rest-pose fix |

---

## FOV sync note

FOV point syncing with Blender: **FOV = 16** in Studio gives similar margin / almost match (empirical; tune per lens).

---

## Summary answer

| Question | Answer |
|----------|--------|
| Bone vs Part for camera? | **Same export as weapon** — Blender bones OK; Studio reads **named markers** (`Lens`, `Aim`) |
| Use bones at all? | **Yes in Blender** if you want; conflict was only “don’t trust skinned mesh Front arrow” |
| One or two markers? | **Two (`Lens` + `Aim`)** for pos + look-at clarity; one part only if fully glued offset |
| Why Front arrow lies? | Marker not keyed / not on chain / edit mode / axis contract — **not** a reason to abandon Part rig |

**Your call:** adopt **Lens + Aim** template in Studio + Blender, keep FOV separate, validate with calib arrows not Studio gizmo.
