---
title: "Feature FX — reuse split"
date: 2026-08-11
feature_area: vfx
doc_type: design
status: active
tags:
  - Devlog/Kit/feature
  - Devlog/Kit/vfx
related:
  - "[[Kit/Feature/VFX/Ochestrator-map]]"
  - "[[Kit/Feature/StarterKit/Folder-Map]]"
  - "[[Product/Feature/CoreLog/Heal-Cloud-VFX-Playbook]]"
---

# Feature FX — reuse split

> **Goal:** grow Feature FX the same way forever — shared **play engine** in vendor, **dumb skins** + **triggers** per game, extract into kit only when you personally say `extract VFX "X"`.

---

## 1) Understanding (locked)

### Four layers

| Layer | Owns | Lives where |
|-------|------|-------------|
| **Engine** | How FX plays (clone, follow, trail orbit, prune, stage scale knobs) | `vendor/StarterKit` |
| **Contract** | Tags + folder recipe every skin must obey | Kit docs + engine expectations |
| **Skin** | Look / weight (particles, meshes, cloud bundle IDs) | **Game** assets + game registry |
| **Trigger** | When / for whom it fires | **Game** skills, remotes, UI |

### Config / AOE (future)

| Concern | Owner |
|---------|--------|
| AOE / hitbox / damage shape | Gameplay (server) — never on the art Folder |
| FX style knobs (matrix below) | Engine reads **payload style**; game sends numbers / profile ids |
| Art pieces | Dumb — no AOE math |

Priority when playing: **payload style > card defaults > asset attrs > script constants**.

### Style matrix (what each knob actually means)

Do **not** treat one `radius` as “resize the whole FX Folder.” Knobs are **family-aware**:

| Knob | Typical meaning | Works well on | Weak / don’t assume |
|------|-----------------|---------------|---------------------|
| **radius** | Stage / emission size (orbit radius, particle spread scale) | Particle systems, trail orbit paths, **orb-storm style rings** | Auto-scale every mesh Part in a pack |
| **speed** | Playback / motion rate | Trail spiral `Speed`, timed orbits | Hitbox tick rate (gameplay) |
| **color** | Tint **whole** particle (or trail) set | All emitters / trails in the played system | Redrawing individual sprites |
| **count** | **Burst spawn** — how many times the **whole** particle system (or part/model projectile unit) spawns | Particle bursts, part/model projectiles | “More triangles inside one mesh” |

### AOE size vs FX stage radius (important)

These are **two different numbers**:

| Field | Layer | Job |
|-------|--------|-----|
| Gameplay **AOE / hitbox radius** | Server shape / damage | Who gets hit |
| FX **`vfxStyle.radius`** | Presentation stage | How wide orbit / orbs / particle stage **looks** |

**Today (Phase B — shipped):** FX stage grows **only if** something puts a number into `vfxStyle.radius` (card, harness, or future mod). Raising gameplay AOE alone does **not** auto-widen Heal orbit / orb-storm rings.

**Required later (Phase C — not built yet):** a **bridge** that copies (or scales) gameplay AOE radius → `vfxStyle.radius` for FX families that use stage radius (orbit trails, orb rings, storm circles). Example: Orbs of Storm — when a skill mod adds `+40% AOE`, hit sphere grows **and** the same factor (or mapped value) is written into `vfxStyle.radius` so the orb orbit reads larger. Bridge lives in **game skill/effect wiring**, not inside dumb assets.

Until Phase C exists, authors who want matching look must set `vfxStyle.radius` explicitly next to the AOE number.

### Modifiable knobs (authoring gate)

When making a **new** Feature FX, treat style knobs (`radius`, `speed`, `count`, `colorProfileId`, …) as **unmarked** until decided.

| Who | What to do |
|-----|------------|
| **You (author)** | State which knobs are **modifiable** (= change/scale with payload / skill mods) vs **fixed** (asset/attrs only) |
| **Agent** | If a knob comes up and mark is unclear → **ask** before assuming payload-driven scale |
| **Docs / Feature note** | Record the marks for that FX so later work does not re-guess |

Skill: `@vfx-modifiable-params`

**Starter-kit orbit (Heal / TrailSpiral\*):** leave **attribute-driven** behavior as-is. Do not refactor orbit defaults for “modifiable” consistency unless you explicitly ask. Payload `vfxStyle` may still override when you pass it; the kit orbit path itself stays the starter baseline.

### Color profiles (preferred, **opt-in**)

- Skills / mods send **`colorProfileId`** and/or **`tiltOverlayProfileId`** — omit both → **asset colors stay**.
- Kit owns **named profiles** (`Shared.vfx.VfxColorProfiles`):
  - `solid` — one Color3
  - `overTime` — `ColorSequence` over play life
  - `rainbowOffset` — procedural hue turns (`cycles` + `offset`)
  - `tiltOverlay` — **second layer** (hue tilt + optional tint), applied on top of base profile **or** existing asset Color
- **Not the same as trail ColorOverTime** — TrailSpiral samples `ColorOverTimeSequence` along trajectory; tilt overlay is a payload tint/hue layer.
- Engine resolves ids → applies to the **whole particle/trail set** for that play when set.
- Example: `{ colorProfileId = "heal_soft", tiltOverlayProfileId = "tilt_gold" }` or tilt-only on asset defaults.

### Extract command

- Phrase: `extract VFX "X"` (see skill `@extract-vfx`)
- **Only** when you say that phrase after you feel satisfied
- Moves **engine / play** (+ optional play-only mocktest), not skins or triggers

### Asset mountain rule

- Do not grow a second full art set inside vendor
- Prefer few hero skins × many configs
- Archive weak looks; do not PushBack every game’s shipping art

---

## 2) Plan (Feature FX development path)

### Phase A — Habit + gates (now)

1. Use `@extract-vfx` only on explicit extract phrases.
2. Keep Heal play bugs/fixes in vendor engine; keep Heal **look** IDs in game registry.
3. Mocktest may call play; production triggers stay in game.

### Phase B — Style payload — **done (family-aware)**

1. Schema: `VfxStyle` + `VfxColorProfiles` + `VfxStyleApply` in vendor.
2. Knobs: `colorProfileId?`, `tiltOverlayProfileId?`, `speed`, stage `radius`, burst `count`.
3. Thread: `play_vfx.vfxStyle` → remotes → bridges → particle + trail apply.
4. Profiles: heal / element / rainbow / tilt_* (see `VfxColorProfiles.listIds()`).
5. Color apply is **opt-in** — harness/`mock_heal` do not force a color profile by default.
6. Particle `radius` scales emitter Size vs design ref (10); trail sets StartRadius/EndRadius.

### Phase C — Shape separate from style (**not done**)

1. Gameplay AOE/projectile effects own hit detection.
2. **Bridge (required for orb-storm / orbit FX):** when AOE radius changes (base skill or mod), map it into `vfxStyle.radius` for stage-radius families so orbit/orb rings grow with AOE. Document the mapping (1:1 or scale curve) per skill family.
3. Still no hitbox attributes on VFXset assets.
4. Until this ships: set `vfxStyle.radius` by hand if look must match AOE.

### Phase D — Delivery modes (later)

1. Adapters: at_target / aoe burst / projectile / nova — same engine.
2. Part/model projectile: **count** = whole-unit burst spawns.
3. New skins per game; universal behaviors → PushBack vendor.

### Phase E — Curate

1. Cap new skin packs; reuse + retint/rescale first.
2. When it feels like a mountain: cut weak skins, don’t dump into the template.

---

## 3) Per-FX lifecycle

```text
Prototype in game/mocktest
  → polish until satisfied
  → YOU say: extract VFX "X"
  → engine → vendor (PushBack when you ask push template)
  → next game: Pull engine + own skin + own trigger
```

---

## 4) Related skills

| Skill | Role |
|-------|------|
| `@extract-vfx` | Explicit promote play → vendor |
| `@vfx-modifiable-params` | Mark / ask which knobs are payload-modifiable |
| `@vfx-orchestrator-wiring` | Tags / attrs / play wiring |
| `@vfx-broadcast` | Remotes / witnesses |
| `@mocktest-feature-mirror` | Harness placement |
| `@skill-effect-pipeline` | Card → `play_vfx` (game) |
