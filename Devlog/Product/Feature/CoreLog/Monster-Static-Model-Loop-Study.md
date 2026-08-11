---
title: "Monster static model set loop — study (potential)"
date: 2026-06-20
feature_area: core-log
doc_type: study
status: potential
tags:
  - devlog/feature
  - devlog/core-log
  - game/monster
  - performance
related:
  - "[[Card-Summon-Battle-Core]]"
  - "[[Zone-Totem-spawn-responsibility]]"
  - "[[Feature/Architecture/Monster-Behavior-Component-Architecture]]"
  - "[[PlaceLimit-strategy]]"
  - "[[Asset-Batch-Architecture]]"
aliases:
  - Static model frame loop
  - 3D monster pose loop
---

> [!abstract] Status
> **Potential feature — not implemented.** Study note for horde-scale world monsters (e.g. 100 on screen). Compares **static 3D pose loops** vs **bone rigs** vs the repo’s current **2D billboard flipbook** path (`MonsterSpriteComponent`).

# Monster static model set loop — study

## 1. What this is

A **static model set loop** animates a monster by cycling **pre-authored 3D poses** — whole static meshes — instead of deforming a skinned bone rig.

Each “frame” is a discrete pose (like 3D stop-motion):

```text
WolfMonster (Model)
  Root (Part)
  Frames/
    Idle_1 (MeshPart)   ← pose A
    Idle_2 (MeshPart)   ← pose B
    Idle_3 (MeshPart)   ← pose C
    Idle_4 (MeshPart)   ← pose D
```

At runtime: show one frame, hide the rest; advance on a timer (e.g. 6–10 FPS).

**Not the same as:**

| Technique | What it is |
|-----------|------------|
| **2D image flipbook** | `BillboardGui` + `ImageLabel` + `ImageRectOffset` — see `MonsterSpriteComponent` |
| **Bone / skinned rig** | `AnimationController` + skinned `MeshPart` + bone deformation |
| **Static model set loop** | Toggle visibility between **static** mesh poses (this doc) |

Authoring can also use `Special/Set1`, `Set2`, … folders (same idea as equipment sets) — each set is a static pose model swapped in the loop.

---

## 2. Why consider it

Goal: **many monsters on screen** (totem waves, zone hordes) with **real 3D presence** (ground contact, lighting, slight rotation) without bone-rig cost.

Observed: cloning ~100 static-loop monsters **works in Studio** on PC. That is a valid signal, but Studio ≠ shipped mobile performance — still needs pooling, LOD, and instance budgeting.

---

## 3. Cost comparison (~100 units)

| Approach | Render | Animation | Typical instance budget | Best for |
|----------|--------|-----------|-------------------------|----------|
| **2D billboard flipbook** | Cheapest | Client `ImageRect` step | ~1 Part + GUI per unit | Maximum horde count |
| **Static model set loop** | Medium (static mesh, no skinning) | Visibility swap / pose step | `units × frames` MeshParts stored | 3D hordes, stylized stepped motion |
| **Bone / skinned rig** | Heaviest (GPU skinning) | `Animator` + bone transforms | Many parts + skinned mesh per unit | Boss, player, small elite count |

**Rule of thumb**

- **100+ mobs** → static loop or 2D sheet  
- **≤ ~10–15** important units → bone rig OK  
- **Hybrid** is common: sprites/static loop for fodder, rig for showcase units

---

## 4. “Every clone holds all frames”

When you **clone** a monster template, Roblox copies the **entire hierarchy** — including every frame mesh — even if only one is visible.

Example: template has 4 idle frames; spawn 100 wolves:

```text
100 monsters × 4 frame meshes = 400 MeshParts in the DataModel
```

- **Drawn:** ~100 (one visible frame per wolf)  
- **Stored:** 400 instances (memory, clone cost, cleanup, replication overhead)

Hidden frames (`Transparency = 1`) are cheaper to **render** but still **exist** as instances.

> [!warning] Instance math
> Total MeshParts ≈ **`activeMonsters × framesPerMonster`**, not just `activeMonsters`.

Mitigations:

- Fewer frames (4 idle beats 12)  
- **1 MeshPart per frame** (avoid multi-part poses for fodder)  
- **Object pooling** (see §5) — avoid re-cloning every wave  
- LOD: freeze animation off-screen / far away  

---

## 5. Object pooling

**Problem:** destroy + clone every wave repeats full clone cost.

```text
Wave 1: Clone 100 → fight → Destroy 100
Wave 2: Clone 100 → fight → Destroy 100   ← pays clone cost again
```

**Pooling:** create instances once; hide and reuse between waves.

```text
Startup: pre-create 100 wolf models (or grow pool on demand)
         store unused in ServerStorage.MonsterPool or off-map

Wave 1: pull 100 from pool → PivotTo spawn → show frame 1
On death: hide → return to pool (do NOT Destroy)

Wave 2: reuse same 100 → reposition → reset state
```

Per-type pools:

```text
WolfPool   → wolf waves only
SlimePool  → slime waves only
```

Reset on checkout (conceptual):

- `PivotTo(spawnCFrame)`  
- `Parent = workspace.Monsters`  
- show frame 1, hide others  
- reset HP / tags / collision / attributes  

Pooling **does not reduce** total instance count while 100 are live; it **avoids repeated clone/destroy churn** between waves.

---

## 6. Authoring guidelines (if adopted)

| Do | Avoid |
|----|-------|
| 1 `MeshPart` per frame | Skinned rig for every fodder mob |
| 6–10 FPS loop for idle/walk | 30 FPS smooth walk at horde scale |
| Shared template in `ReplicatedStorage` / batch load | Unique model per spawn instance |
| Pool by monster type | `Destroy()` + `Clone()` every wave |
| `CastShadow = false` on fodder | Shadows on 100 meshes |
| LOD: lower FPS or freeze when far | Always animating all units |
| Client-driven frame step (like flipbook client) | Server stepping every frame per mob |

Optional bundle layout (mirrors equipment `Special/SetN` naming):

```text
MonsterModel (Model)
  Root (Part)
  Frames/              ← or Special/Set1..SetN as static pose models
    Walk_1 .. Walk_N
  AnimationController  ← NOT required for visibility-swap loop
```

---

## 7. Relation to current repo

Today, totem-spawned world monsters use **2D billboard flipbook**:

| Piece | Role |
|-------|------|
| `MonsterSpawnVisual.luau` | Server builds host Part + billboard + sheet attrs |
| `MonsterSpriteComponent.luau` | Shared attach / flipbook step |
| `MonsterWorldFlipbook.client.luau` | Client cycles `ImageRect` on tagged `monster` parts |
| `MonsterAnimationService.luau` | Sheet grid + named ranges |

A static model loop would be an **alternate visual lane** — same battle/sim logic, different world visual component. Possible seam:

```text
MonsterSpawnVisual.createHost()
  ├─ sprite sheet (current)
  └─ static frame model (potential)
```

Monster def could carry `visualMode = "sprite" | "staticLoop"` plus frame metadata (FPS, range names).

---

## 8. Open questions (before implementation)

1. **Server vs client visuals** — follow summon pattern (invisible server anchor + client display clone) or server-owned visible models?  
2. **Batch loading** — static frame meshes per monster type via `[[Asset-Batch-Architecture]]` / place limits (`[[PlaceLimit-strategy]]`).  
3. **Single update loop** — one Heartbeat for all active loops vs per-monster connections (flipbook client today uses per-part connections; batch at scale).  
4. **Hybrid roster** — which catalog ids stay 2D vs get 3D static loops?  
5. **Mocktest** — `VfxCloudHarness`-style panel or dev spawn for frame-rate / pool stress before totem integration.

---

## 9. Decision summary

| Question | Answer |
|----------|--------|
| Static loop vs bones for 100 mobs? | **Static loop** (bones reserved for low-count units) |
| Static loop vs 2D sheet for max performance? | **2D sheet** wins; static loop wins on **3D look** |
| Pooling required? | **Recommended** for repeated waves, not strictly for one-shot 100 spawn |
| Implemented? | **No** — study only |

---

## 10. References

- Current sprite path: `src/shared/Battle/MonsterSpriteComponent.luau`, `src/server/Battle/Monsters/MonsterSpawnVisual.luau`, `src/client/MonsterWorldFlipbook.client.luau`  
- Spawn responsibility: `[[Zone-Totem-spawn-responsibility]]`  
- Behavior composition: `[[Feature/Architecture/Monster-Behavior-Component-Architecture]]`
