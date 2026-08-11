---
name: vfx-modifiable-params
description: >-
  [Luau][Roblox][VFX] Authoring gate for Feature FX knobs (radius, speed, count, colorProfileId, etc.).
  Use when creating or tuning a new FX, wiring vfxStyle, or when speed/radius/count/color appear and it is
  unclear whether they should scale with skill mods/payload. User may mark knobs modifiable; if unsure,
  agent must ask before assuming payload-driven scale. Pair with Feature-FX-Reuse-Split.md. NOT for
  gameplay hitbox math alone, and do not rewrite starter-kit orbit attribute defaults unless asked.
disable-model-invocation: true
---

# VFX modifiable params (authoring gate)

Canonical doc: `Devlog/Kit/Feature/VFX/Feature-FX-Reuse-Split.md` § Modifiable knobs  
Reuse layers: engine / contract / skin / trigger — same doc.

---

## Intention

When building a Feature FX, every style knob (`radius`, `speed`, `count`, `colorProfileId`, …) is either:

| Mark | Meaning |
|------|---------|
| **modifiable** | Changes or scales with **payload** (`vfxStyle` / skill mods / future AOE bridge) |
| **fixed** | Stays on asset attrs / authored look; payload should not fight it |

**Do not guess.** Either the user marks it, or you **ask**.

---

## User phrases (marking)

Treat these as explicit marks for the named FX / knobs:

- `modifiable: radius, speed` / `this FX radius is modifiable`
- `config for this FX is modifiable` (ask which knobs if unclear)
- `fixed: count` / `leave orbit attrs alone`
- Table or list in chat / Feature note: `modifiable = …`

When they mark **modifiable**, document it on that FX (Product Feature note or kit contract row) and wire `vfxStyle` (or future bridge) accordingly.

---

## Agent rules

1. **New FX / new knob appears** (speed, radius, count, color, spawn burst, …):
   - If user already marked modifiable/fixed → follow the mark.
   - If **unsure** → **ask once**, short:
     > For this FX, should **radius / speed / count / color** be **modifiable** (scale with payload/mods) or **fixed** (asset defaults only)?
   - Do **not** silently make every knob payload-driven.

2. **Starter-kit orbit (Heal trail / TrailSpiral\* attribute path):**
   - **Leave as-is** unless the user explicitly asks to change it.
   - It is already **attribute-driven** in the kit; do not refactor orbit defaults “for consistency” during unrelated FX work.

3. **Phase C AOE bridge** only applies to knobs marked **modifiable** for stage-radius families — never invent bridge behavior for fixed looks.

4. After marks are known, record them in the FX’s Feature note (or reuse-split checklist) so later sessions don’t re-ask.

---

## Output when marking / asking

```markdown
## FX param marks — <FX name>
| Knob | modifiable / fixed | Notes |
|------|--------------------|-------|
| radius | … | …
| speed | … | …
| count | … | …
| colorProfileId | … | …

**Ask (if any):** …
**Orbit/starter-kit:** leave attribute-driven path alone (unless user said otherwise)
```

---

## Related

- `@vfx-orchestrator-wiring` — tags / play wiring  
- `@extract-vfx` — promote play to vendor after satisfaction  
- `@skill-effect-pipeline` — card `vfxStyle`  
- Starter orbit: do not “improve” attribute-driven Heal orbit unless asked  
