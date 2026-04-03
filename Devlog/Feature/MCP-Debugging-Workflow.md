# MCP Debugging Workflow (No Copy/Paste)

From now on, basic feature debugging uses the Cursor ↔ Roblox Studio MCP bridge directly, so we do not rely on manual copy/paste into Studio Output or Command Bar.

---

## Decision

- Use MCP as the default path for quick debug actions:
  - print/log checks
  - quick Luau probes
  - hierarchy inspection
  - basic runtime validation
- Keep Rojo as the source-of-truth for project structure and code sync.

In short: **Rojo for structure/sync, MCP for live debug and inspection.**

---

## Why this change

- Faster feedback loop for small feature checks.
- Fewer manual steps and less context switching.
- Lower risk of copy/paste mistakes between editor and Studio.

---

## Standard flow (basic feature debug)

1. Edit code in workspace files (normal Git + Rojo workflow).
2. Use MCP to run quick checks in Studio:
   - `execute_luau` for probe prints and tiny runtime checks.
   - `search_game_tree` / `inspect_instance` for hierarchy validation.
   - `get_console_output` for confirming runtime logs.
3. Apply fixes in source files, then re-verify with MCP.

---

## Scope

This rule is for **basic debugging and validation**.

For larger refactors, full system testing, and release checks, continue using normal test and integration workflows.

---

## Notes

- This Devlog note is documentation-only and stays in `Devlog/` (not part of Rojo sync targets).
