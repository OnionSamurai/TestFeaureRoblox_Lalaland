---
name: shared-vs-server-security
description: >-
  [Luau][Roblox][Security] Where modules live — src/shared (client-visible) vs src/server (authority).
  Use when adding modules, moving defs to ReplicatedStorage, validation, cooldowns, damage/economy,
  require paths from Shared, or when the user asks shared vs server, exploit surface, authoritative
  data placement. Read Devlog/Security/Module-Organization-Security.md. NOT for folder layout inside
  one feature (feature-module-packing) or cross-scope vocabulary (scope-layer-design) — pair with those.
disable-model-invocation: true
---

# Shared vs server security

**Rule:** Everything in `src/shared` → `ReplicatedStorage` is **readable by clients**. Assume they see validation rules and tunings.

**Canonical doc:** `Devlog/Security/Module-Organization-Security.md`  
**Authority roles:** `Devlog/Guideline/Data-Roles-And-Scope-Glossary.md` · `@scope-layer-design`  
**Battle defs:** `Devlog/Feature/CoreLog/Battle-Content-Suite.md` §7.1 — authoritative data under `src/server/Battle/Data/` only

---

## Decision table

| Put in `src/shared` | Put in `src/server` only |
|---------------------|---------------------------|
| Constants / public IDs | Validation (legality, cooldowns, permissions) |
| Pure helpers (no hidden state) | State writes / economy / damage math |
| UI labels, view registries, icon keys | Business rules (levels, costs, drop tables) |
| Client UX detection (server re-checks) | Server authority actions (grant item, set HP) |
| Wire **types** / snapshot shapes | Entity **defs** with secret tunings |
| Pure evaluator math (inputs from server) | Catalog registries clients must not substitute |

**When unsure → server first.** Safe code can move to shared later; exposed secrets cannot be un-exposed.

---

## Remote pattern

```text
Client: intent only (id, target, request token)
Server: validate → mutate state → mirror/snapshot to client
```

- Never trust client-side validation as authority.
- Shared detection OK for UX; server **must** re-validate every action.

---

## Repo layout (this project)

```text
src/server/Battle/Data/     -- authoritative card/monster/zone defs
src/shared/Battle/Types.luau, View/, Modifiers/Evaluator  -- shapes + pure math; server supplies inputs
src/server/<Feature>/       -- validate, apply, persist
src/shared/<Feature>/       -- safe workers + types only
```

Do **not** `require(Server...)` from modules under `src/shared` used by client.

---

## Checklist (new or moved module)

1. Does it **decide** legality, cost, reward, or persistent state? → **server**
2. Does it expose **tuning** clients could abuse? → **server defs**
3. Is it **pure** (same output for same input, no secret tables)? → may be **shared**
4. Is it only for **display** or client prediction UX? → **shared** + server validates
5. Will client `require` this? → if yes, re-scan rows 1–4
6. Moving from server → shared? → explicit security review; default **reject**

---

## Anti-patterns

- Validation in `src/shared` because “client needs it too”
- Server trusts a boolean the client computed
- Full card/monster catalogs in `ReplicatedStorage.Shared`
- Mutable singleton state in shared modules
- Duplicating authority in shared “for convenience”

---

## Handoffs

| Situation | Use |
|-----------|-----|
| Authority vs mirror across session/profile | `@session-profile-source-of-truth` |
| Cross-feature bridges, data roles | `@scope-layer-design` |
| Where bootstraps and feature folders go | `@feature-module-packing` |
| Remotes / FireServer intent | `@remote-networking` |
| Full exploit audit (PR / feature / release) | `@exploit-checklist` |

---

## Output format

```markdown
## Module: …
- Placement: shared | server
- Why: …
- Client requires? yes/no
- Server validates on remote? yes/no

## Risks if misplaced
- …
```
