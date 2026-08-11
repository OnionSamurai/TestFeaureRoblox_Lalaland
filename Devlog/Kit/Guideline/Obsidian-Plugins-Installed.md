# Obsidian plugins (this vault)

Vault root: **`Devlog/`**. Plugin list is defined under **`.obsidian/`** in that folder.

---

## Community plugins (enabled)

| Plugin id | Name / role |
|-----------|-------------|
| `calendar` | **Calendar** — browse dates; works with Daily notes. |
| `table-editor-obsidian` | **Table Editor** — edit Markdown tables visually; file format stays pipe tables. |
| `obsidian-tasks-plugin` | **Tasks** — task metadata, queries (`tasks` code blocks), filters. |
| `advanced-canvas` | **Advanced Canvas** — extra Canvas UX on top of core JSON Canvas files. |

Source of truth: **`Devlog/.obsidian/community-plugins.json`**.

---

## Core features (selected)

From **`Devlog/.obsidian/core-plugins.json`**: **Bases**, **Daily notes**, **Templates**, **Canvas**, **Graph**, **Properties**, **Backlinks**, etc.

---

## Cursor skill for AI

When you want the assistant to **emit Tasks syntax**, **tables**, **daily-note-friendly links**, or **Canvas-aware** content for this vault, invoke **`obsidian-devlog-plugins`**:

- Path: **`.cursor/skills/devlog/obsidian-devlog-plugins/SKILL.md`**
- Or say: *use the obsidian-devlog-plugins skill*

Cursor cannot run Obsidian; the skill only aligns **Markdown / `.canvas`** with what those plugins expect.

---

## Related

- **`[[Obsidian-Devlog-Workflow]]`**
- **`[[Central-DebugLog-Architecture]]`** (unrelated to Obsidian plugins—debug logging code)
