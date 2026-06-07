---
name: obsidian-devlog-plugins
description: >-
  [Obsidian vault][Devlog/meta] Targets this repo vault `Devlog/` with Tasks, Calendar, Table Editor,
  Advanced Canvas plus core plugins (Bases, Daily notes, Canvas, Templates). Use when edits live under `Devlog/**`,
  when parsing `![[`/`![](` image paths into on-disk reads, or conversations mention Devlog tooling. Produce syntax
  those plugins consume; Cursor cannot launch Obsidian. NOT for generic `.md` outside Devlog conventions—pair with
  obsidian-markdown; NOT for Wally/Luau package selection—package-docs.
---

# Obsidian Devlog vault — installed plugins skill

The vault is **`Devlog/`** in this repo. **Community plugins** (see `Devlog/.obsidian/community-plugins.json`): **Calendar**, **Table Editor**, **Tasks**, **Advanced Canvas**. Core plugins enabled include **Bases**, **Daily notes**, **Templates**, **Canvas**, **Graph**, **Properties**.

When the user asks for notes, task lists, tables, daily/calendar flows, or richer Canvas work in Obsidian, **prefer syntax and structures below** so pasted content works in their install.

---

## Tasks (`obsidian-tasks-plugin`)

**Purpose:** Task queries, due dates, recurrence, filtering across the vault.

**Inline tasks** use checklist lines with optional **Tasks emoji metadata** (plugin parses these):

```markdown
- [ ] Example task 📅 2026-05-10 ⏫
- [x] Completed task ✅ 2026-05-05
```

Common metadata (not exhaustive—match [Tasks docs](https://publish.obsidian.md/tasks/) when unsure):

| Token | Meaning |
|-------|---------|
| `📅 YYYY-MM-DD` | Due date |
| `⏰ YYYY-MM-DD` | Scheduled |
| `🛫 YYYY-MM-DD` | Start date |
| `⏫` `🔼` `🔽` | Priority high / medium / low |
| `➕ YYYY-MM-DD` | Created |
| `✅ YYYY-MM-DD` | Done date |
| `🔁 every week` etc. | Recurrence |

**Query blocks** (Tasks reads fenced blocks with language `tasks`):

````markdown
```tasks
not done
due before in two weeks
path includes Feature
```
````

Use queries when the user wants a **dashboard** of tasks from Devlog paths. Scope `path` / `folder` to avoid scanning the whole repo.

---

## Calendar

**Purpose:** Calendar UI + navigation; pairs with **Daily notes** (core).

**For the AI:** Do not assume a single global daily-note path—respect Obsidian **Daily notes** settings if the user states them. Typical patterns:

- `Daily/YYYY-MM-DD.md` or `Journal/2026-05-05.md`

When linking “today’s note,” use wikilinks the user’s layout expects, e.g. `[[2026-05-05]]` or `[[Daily/2026-05-05]]`.

Suggest **backlinks** from feature docs to dated notes when they want a decision log.

---

## Table Editor (`table-editor-obsidian`)

**Purpose:** GUI table editing; storage is still **GitHub-flavored Markdown tables**.

**For the AI:** Output valid pipe tables with header row and separator:

```markdown
| Column | Column |
|--------|--------|
| A      | B      |
```

Avoid broken column counts. For wide specs, split tables or use **callouts** + short tables.

---

## Advanced Canvas (`advanced-canvas`)

**Purpose:** Extra Canvas UI (presentation-style workflows, layout aids) on top of core Canvas.

**For the AI:**

- **`.canvas` files** remain **JSON Canvas**. Follow **`json-canvas`** skill (`.cursor/skills/devlog/json-canvas/SKILL.md`) for nodes/edges/groups.
- Advanced Canvas does **not** change the on-disk JSON schema for basic nodes; generated maps should still open in Obsidian.
- If the user asks for “slides” or presentation flows, describe structure in Canvas groups/nodes or refer them to plugin docs—avoid inventing nonstandard JSON fields unless the user confirms their Advanced Canvas version supports them.
- **Vault-safe file cards (required for this repo):**
  - In Devlog vault canvases, only create `type: "file"` nodes for paths that are inside **`Devlog/`**.
  - For any path outside `Devlog/` (for example `src/...`, `tools/...`, `.cursor/...`), create a **`type: "text"` reference card** that shows the path and summary instead of a file node.
  - Reason: Obsidian vault resolution for this project is rooted at `Devlog/`; outside paths can show “could not be found” cards in-app.

---

## Core: Bases & Daily notes & Templates

- **Bases:** Optional `.base` files — use **`obsidian-bases`** skill (`.cursor/skills/devlog/obsidian-bases/SKILL.md`).
- **Daily notes:** Filename/date conventions—confirm with user or vault layout.
- **Templates:** Frontmatter + repeatable sections—respect existing Devlog YAML patterns (`Guideline/Feature-Package-Devlog-Organization.md`).

---

## Combined workflow hints

1. **Devlog feature doc + Tasks:** Use `- [ ]` items with `📅` for follow-ups; add a `tasks` query block at the bottom of hub notes (e.g. `Feature/README`).
2. **Tables:** Use GFM tables for matrices (packages × features, RPC lists).
3. **Canvas:** Cross-link `[[Feature/...]]` nodes to Markdown notes; keep `.canvas` under `Devlog/` when helpful.

---

## Embedded images — Cursor agents (parse links, read files)

Obsidian pasted images usually appear as **`![[filename.ext]]`** (often under vault root like `Devlog/`). **Cursor Markdown preview often does not render `![[ ]]`**. That does **not** block agents: explicitly **extract paths from the note, resolve them against the filesystem, then `Read` each image**.

### When this applies

- User attaches or names a **`Devlog/**/*.md`** note **and** wants **what images show**, thumbnails described, OCR intent, diagrams explained, etc.
- User says variants of: **“parse image links”, “follow embeds”, “read pasted images”, “analyze what’s embedded.”**

Treat that as mandatory **read-file follow-through**, not only quoting the Markdown line.

### What to scan in the Markdown

1. **Obsidian image embed:** `![[…]]`
   - Strip optional sizing: everything after **`|`** (e.g. `![[diagram.png|400]]` → `diagram.png`).
   - Filename only (no slash): **`Devlog/<filename>`** first (vault root convention in this repo). If missing, **`glob`/search under `Devlog/`** for that basename.
   - Path inside wiki: **`Devlog/` + inner path**, e.g. `![[Feature/x.png]]` → `Devlog/Feature/x.png`.
2. **CommonMark/GFM:** `![alt](url-or-path)`
   - Resolve **`path`** **relative to the directory of the `.md` file** (normalize `.` / `..`).
   - `http(s)://`: use **`WebFetch` / fetch** rules if the task needs remote images; workspace images are preferred for repeatable analysis.

Ignore non-image wikilink embeds in this workflow unless the user asks (**`![[Note]]`** is a note embed, not a raster path).

### Agent algorithm (minimal)

1. **Read** the target note(s).
2. **Regex/list** every `!\[\[...\]\]` and `\]\(` image target after stripping `|` suffix for wikilinks.
3. **Resolve** to absolute repo paths (`i:\...@\Feature_dev\Devlog\...` or workspace-relative **`Devlog/...`**).
4. **`Read`/open each resolved file** (PNG, JPG, GIF, WEBP—skip unknown types unless asked).
5. **Answer from pixels** — short description of subject, UI, diagrams, relevance to the conversation.

If resolution fails after search, tell the user the **basename** searched and suggest fixing the embed or moving the file.

### Optionally improve Cursor Markdown preview + agents

Prefer **dual form** only when the user wants preview in Cursor: keep Obsidian **`![[]]`**, or replace with **`![caption](../relative/path/to.png)`** so **standard Markdown** previews work. Paths must stay **within `Devlog/`** and mirror real folders.

---

## Limits (tell the user if relevant)

- **Cursor does not execute Obsidian plugins.** Skills only shape **file contents**.
- Plugin versions change behavior—when uncertain, link official docs or ask the user to confirm settings.

---

## Related files in repo

- `Devlog/Guideline/Obsidian-Plugins-Installed.md` — inventory + versions
- `Devlog/Guideline/Obsidian-Devlog-Workflow.md` — vault + Cursor workflow
- `.cursor/skills/devlog/obsidian-markdown`, `obsidian-bases`, `json-canvas` — Kepano-style syntax skills
