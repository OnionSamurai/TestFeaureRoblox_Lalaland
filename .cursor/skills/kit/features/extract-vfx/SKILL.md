---
name: extract-vfx
description: >-
  [Luau][Roblox][VFX] Extracts a satisfied Feature FX play path into vendor/StarterKit (engine only).
  Use only when the user explicitly says extract VFX "X", extract VFX X into vendor, or PushBack that
  VFX play logic — never from "looks good" / "satisfied" alone. Moves play/orchestrator/mocktest play
  callers; leaves game triggers, skins, and hitboxes in the game. Pair with Feature-FX-Reuse-Split.md.
  NOT for authoring new looks, skill damage, or auto-promoting assets.
disable-model-invocation: true
---

# Extract VFX into vendor

**Command (user must say this — do not invent the request):**

- `extract VFX "Heal"`
- `extract VFX Heal`
- `extract VFX Heal into vendor`

**Hard gate:** run this skill **only** after that explicit extract phrase.  
“Looks good”, “satisfied”, “keep going”, or polish passes are **not** extract permission.

Canonical reuse model: `Devlog/Kit/Feature/VFX/Feature-FX-Reuse-Split.md`

---

## Intention

Promote a **Feature FX play engine** (how it plays) into the kit so the next game wires triggers + skins only.  
Do **not** promote game triggers, hitboxes, or shipping art packs.

---

## Layer checklist (what may move)

| Move to `vendor/StarterKit` | Stay in game (`src/`, Product, game assets) |
|-----------------------------|-----------------------------------------------|
| Orchestrators / trail behaviors / prune / target-follow play | Card/`play_vfx` / remotes / when-to-fire |
| Payload style knobs the engine already understands | Hitbox / damage / AOE legality |
| Optional kit mocktest that only **calls play** | Game G-menu wiring that is product-specific |
| Kit docs for the contract (tags/layout) | `VfxCloudBundleRegistry` skin bundle IDs |
| | RS/cloud **looks** (dumb assets) |

**Rule:** dumb assets stay dumb. Extract **play logic**, not a second copy of the mountain of art.

---

## Agent workflow

### 1) Confirm gate

- Quote the user phrase that authorized extract.
- Name the FX id (`Heal`, …).
- If phrase is missing → **stop** and ask them to say `extract VFX "X"` when ready.

### 2) Inventory (read before edit)

List for FX `X`:

- Play modules already in vendor vs still only under `src/`
- Trigger / bridge modules (must **not** move)
- Asset contract (tags, `Profile/Orbit`, trail mount name)
- Mocktest: play caller vs game-only UI

### 3) Extract plan (show, then do)

Emit a short plan:

```markdown
## Extract VFX: <X>
**Authorized by:** <quoted phrase>
**Move to vendor:** …
**Leave in game:** …
**Contract to document:** …
**PushBack?** ask if unclear (push template vs push project)
```

### 4) Execute

1. Move/confirm play modules under `vendor/StarterKit/shared/vfx` (and client register if kit-owned).
2. Chase requires + Rojo maps (`structural-rename` rule).
3. Keep game bridges calling `VfxManager.play` with payloads — do not pull skill tables into vendor.
4. Update Kit doc / Orchestrator-map contract notes for `X` if layout/tags changed.
5. Update mocktest Featurelist only if harness ownership changed.
6. Do **not** `git commit` / PushBack unless the user asks.

### 5) Done criteria

- Next game can Pull kit and play `X` with its own skin registry + trigger.
- No game remotes or hitbox math inside vendor play modules.
- Shipping look for this game still comes from **game** assets / bundle IDs.

---

## Anti-patterns

- Extracting because FX “seems done” without the extract phrase
- Copying cloud bundle IDs / Heal art into the template as the one true look
- Moving `play_vfx` card defs or battle TargetResolver into vendor
- Maintaining two full visual sets (kit art + game art) for the same FX

---

## Related

- `@vfx-orchestrator-wiring` — tags/attrs/play wiring
- `@mocktest-feature-mirror` — harness placement
- `@vfx-broadcast` — remotes stay game/server policy
- Template sync: `.cursor/rules/kit/template-kit-sync.mdc` (push project vs push template)
