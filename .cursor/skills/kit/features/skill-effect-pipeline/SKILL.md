---
name: skill-effect-pipeline
description: >-
  [Luau][Roblox][Battle] Card play → SkillManager → EffectRegistry → StateManager → BattlePlayVfx.
  Use when adding card effects, heal_flat/play_vfx handlers, SkillExecutor, card def effects table,
  or battle skill VFX bridge. Read Devlog/Feature/CoreLog/Skill-System-Architecture.md. NOT for
  targeting legality alone (battle TargetResolver) or VFX asset attrs (vfx-orchestrator-wiring).
  Pair with scope-layer-design, remote-networking, vfx-broadcast.
disable-model-invocation: true
---

# Skill effect pipeline (battle cards)

**Composable effects on server.** UI sends intent; StateManager owns mutations; VFX is a side effect.

**Canonical doc:** `Devlog/Feature/CoreLog/Skill-System-Architecture.md`  
**Targeting:** `Devlog/Feature/CoreLog/Battle-Targeting-Reorg-Architecture.md` + server `TargetResolver`  
**Card defs:** `src/server/Battle/Data/Card/` (authoritative — `@shared-vs-server-security`)

---

## End-to-end flow

```text
HandApp → BattlePlayCard (remote)
  → BattleNetwork → BattleSession:tryPlayCard
  → TargetResolver (if skill card) → resolvedTargetContext
  → SkillManager → SkillExecutor
  → EffectRegistry[type] → StateManager (authority)
  → play_vfx collects intent → BattlePlayVfx remote
  → BattleSkillVfxClient → VfxManager.play
```

---

## Folder roles

| Module | Job |
|--------|-----|
| `BattleSession` | Energy, hand, route skill cards to `SkillManager` |
| `SkillManager` | Normalize legacy heal fields → `effects[]` |
| `SkillExecutor` | Run effects in order |
| `EffectRegistry` | `effect.type` → handler module |
| `Effects/*.luau` | One file per type (`heal_flat`, `play_vfx`, …) |
| `StateManager` | **Only** place HP/heal/debuff mutations apply |
| `BattleSkillVfxClient` | Server payload → client `VfxManager` |

---

## Adding a new effect type

1. Create `src/server/Battle/SkillSystem/Effects/<type>.luau`
2. Register in `EffectRegistry.luau`
3. Mutate state **only** via `StateManager` APIs
4. If visual: return/emit `play_vfx` payload — do not call `VfxManager` on server
5. Add card def `effects = { { type = "…", … } }` in `Battle/Data/Card/`
6. No new bespoke `BattleSession` branch unless routing changes

---

## Card def shape (preferred)

```lua
effects = {
  { type = "heal_flat", amount = 18 },
  { type = "play_vfx", targetType = "self", vfxSetId = "TaggedVfxOrchestrator", sourcePath = "…" },
}
```

- `targetMode` on card = qualifier (what player may pick) — targeting arch
- `effect.type` = discriminator (which handler runs)
- Legacy `healAmount` still normalized by `SkillManager` — prefer `effects` for new cards

---

## Boundaries

| Layer | Owns |
|-------|------|
| Server effects + StateManager | Damage, heal, legality |
| `BattlePlayVfx` remote | VFX intent after server decided |
| `@vfx-broadcast` | Who receives remote |
| `@vfx-orchestrator-wiring` | Client asset play |

Never apply heal/damage from client VFX modules.

---

## Checklist (new skill card)

1. Card def in `server/Battle/Data/Card/` with `effects` or documented legacy fields
2. Targeting: `targetMode` + server `TargetResolver` if not enemy-only
3. Effect handlers use `StateManager` only
4. `play_vfx` includes resolved target metadata from session
5. Client bridge already listens `BattlePlayVfx` (register orchestrators via `VfxClientOrchestratorRegister`)
6. Janitor on client listeners per battle UI lifecycle

---

## Anti-patterns

- New card = new 200-line `BattleSession` method
- Effect module writes `session.playerHp` directly bypassing `StateManager`
- Gameplay math in `shared` card defs
- Server calls `VfxManager.play` for witnesses
- Duplicated effect logic outside `Effects/` folder

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Play payload / targeting | Battle-Targeting-Reorg + `TargetResolver` |
| Remote `BattlePlayCard` | `@remote-networking` |
| VFX broadcast + wiring | `@vfx-broadcast`, `@vfx-orchestrator-wiring` |
| Cross-scope data roles | `@scope-layer-design` |
