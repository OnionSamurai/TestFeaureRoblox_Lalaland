# Client mocktest (`src/client_mocktest/`)

Dev-only client wiring — **omitted** from `production.project.json`. Folders mirror main feature areas.

```
client_mocktest/
  MocktestEntry.client.luau    ← bootstrap (root only)
  ui/
    CardHand/                  ← mirrors HandApp / CardHand bootstrap
  battle/                      ← mirrors battle flow, zones, combat feedback
  summon/                      ← mirrors summon switch debug, targeting UX
```

| Folder | Mirrors (production) | Scripts |
|--------|----------------------|---------|
| `ui/CardHand/` | `ui/CardHand/HandApp`, `bootstrap/CardHand` | `CardHandUiPreviewMocktest` + `CardHandUiPreviewBoot.client.luau` (**L**), `HandSessionPreviewStore` (types alias `HandSessionStore`) |
| `battle/` | `CardHand.start`, `DamageNumbers`, proximity zones | `BattleModeHarnessMocktest`, `BattleRadiusSpawnMocktest`, `DamageNumberKeysMocktest`, `MockKillActiveSummonSwitchMocktest` |
| `summon/` | `SummonSwitchInput`, heal ray UX | `SummonHighlightHoverMocktest`, `SummonSwitchDebugClientMocktest` |

`*.client.luau` under category folders **self-boot** when `MocktestPolicy` allows.

**Rojo naming:** boot scripts must be `*Boot.client.luau` — never the same base name as the `.luau` module (`Foo.luau` + `Foo.client.luau` both become `Foo` in Studio; `require` breaks).

**Agent:** `@mocktest-feature-mirror` · **Index:** `Devlog/Feature/Moocktestlist/Featurelist.md`
