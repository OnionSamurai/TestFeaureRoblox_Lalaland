# Obsidian vault, Devlog, and Cursor — workflow

This note records how we use **this repo’s Devlog** as an **Obsidian vault** (same folder on disk), with **Cursor** for coding and AI on the same files. Goal: readable notes, sketches/maps in Canvas, tags/metadata for organization — **shared artifacts** so human edits in Obsidian and AI assists in Cursor stay aligned (“same eyes on the same files”).

---

## Why vault + Devlog together

- **Local-first**: Notes are plain Markdown (and `.canvas` JSON) in the repo; you own the data, version with Git, carry the project.
- **Obsidian** is for comfort: reading, linking, graph, **Canvas** for ideation, callouts, quick restructuring.
- **Cursor** does not run Obsidian plugins; it reads **files**. The sync mechanism is: **one tree of files**, opened in both apps as needed.

---

## Obsidian-flavored vs generic Markdown

For a devlog that should feel like a **knowledge network** in Obsidian, prefer:

- **Wikilinks** `[[Note]]` (and heading/block links when useful) for backlinks and the graph.
- **YAML properties** (frontmatter) for consistent fields: e.g. topic, status, area — helps *you* filter and choose what to `@` in Cursor.
- **Callouts** `> [!tip]`, `> [!warning]`, etc. for scannable structure.
- **Embeds** `![[Note]]` when reusing content without duplicating.

Cursor sees all of this as **text**; there is no separate “tag database API” in chat. Tags/properties help by making notes **scannable** and by supporting **targeted** context (attach one note or a folder, not the whole vault).

---

## Tags, properties, and “AI understanding”

- Metadata does **not** automatically make the model query a database. It **does** help when you (or a search) **pick the right files** to include.
- **Token use**: fewer tokens when you attach **summaries**, **MOC / index notes**, or **one** focused doc — not because YAML is magic, but because **less irrelevant text** is in context.

---

## Canvas (`.canvas`)

- Canvas files are **JSON** on disk. Obsidian renders them; Cursor can **read and reason about** the saved file if you `@` it or path it in the chat.
- Typical loop: **draft** map (by hand or with AI help using JSON Canvas / Obsidian conventions) → **tweak layout and labels in Obsidian** → **save** → in Cursor, ask questions or updates **against the current file** so adjustments stay in sync.

---

## Plugins installed in this vault (Tasks, Calendar, Table Editor, Advanced Canvas)

Community plugins are listed in **`Devlog/.obsidian/community-plugins.json`**. For **AI-assisted** note writing that matches those plugins (Tasks emoji metadata, `tasks` query blocks, GFM tables, Canvas habits), use the Cursor skill **`obsidian-devlog-plugins`** — **`.cursor/skills/devlog/obsidian-devlog-plugins/SKILL.md`**.

Human-readable inventory: **`[[Obsidian-Plugins-Installed]]`**.

---

## Obsidian Skills (Kepano) — download and use in this project

**Official source:** [github.com/kepano/obsidian-skills](https://github.com/kepano/obsidian-skills) (Agent Skills spec: [agentskills.io](https://agentskills.io/specification)).

### Installed in this repo (Cursor)

These live under **`.cursor/skills/devlog/`** alongside other categorized project skills. See **`.cursor/skills/README.md`** for the full index. Each folder has a **`SKILL.md`** plus **`references/`** where needed. Invoke by name in chat (e.g. *use the obsidian-markdown skill*) or attach the skill file with `@`.

| Skill folder | Use for |
|--------------|---------|
| `devlog/obsidian-markdown` | Obsidian Flavored Markdown: wikilinks, embeds, callouts, properties, tags. |
| `devlog/obsidian-bases` | Obsidian Bases (`.base`) views, filters, formulas. |
| `devlog/json-canvas` | JSON Canvas (`.canvas`) nodes, edges, groups. |
| `devlog/defuddle` (optional) | Clean markdown from web pages / less noise. |
| `devlog/obsidian-cli` (optional) | Obsidian CLI / vault automation. |

### Refresh from upstream (optional)

A full clone is kept at **`.cursor/obsidian-skills/`** (gitignored) for `git pull` without bloating commits. To update the **copies** Cursor uses, from the repo root in PowerShell:

```powershell
git -C .cursor/obsidian-skills pull
$src = ".cursor/obsidian-skills/skills"
$dst = ".cursor/skills/devlog"
foreach ($n in "obsidian-markdown","obsidian-bases","json-canvas","defuddle","obsidian-cli") {
  Copy-Item "$src\$n" "$dst\$n" -Recurse -Force
}
```

If the clone is missing: `git clone --depth 1 https://github.com/kepano/obsidian-skills.git .cursor/obsidian-skills`

### Other tools (from upstream README)

- **Marketplace:** `/plugin marketplace add kepano/obsidian-skills` then `/plugin install obsidian@obsidian-skills` (in tools that support that UI).
- **npx:** `npx skills add git@github.com:kepano/obsidian-skills.git`
- **Claude Code:** copy repo into **`.claude`** at your vault root; see [Claude agent skills](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview).
- **OpenCode:** clone to `~/.opencode/skills/obsidian-skills` (see upstream README for path details).

---

## Practical checklist

1. Open **`Devlog/`** (or repo root) as the Obsidian vault **and** keep working in Cursor on the same repo.
2. Prefer **wikilinks + frontmatter** on notes that should connect or be filterable.
3. Use **index / MOC notes** when you want one short attachment instead of many long files.
4. After changing **Canvas** or key notes in Obsidian, **save** before asking Cursor to read or update those paths.
5. For AI in Cursor: **`@` specific files or folders** rather than relying on implicit “scan all tags.”

---

## Feature notes + Wally packages

- **`Devlog/Feature/`** holds **feature/design** docs; **`Devlog/Tooling/package-docs/`** holds **package** usage (`PACKAGES_OVERVIEW`, per-library notes).
- When a feature doc depends on libraries, add **`packages`** (and links to **`[[Tooling/package-docs/PACKAGES_OVERVIEW]]`**) in frontmatter — see **`[[Feature-Package-Devlog-Organization]]`**.
- **Feature map (MOC):** **`[[Feature/README]]`** at `Devlog/Feature/README.md`.

---

## Related

- **`[[Feature-Package-Devlog-Organization]]`** — package ↔ feature relation, folder map, YAML template for Feature notes.
- **`[[Feature/README]]`** — Feature devlog index with metadata.
- **`[[Central-DebugLog-Architecture]]`** — `DebugLog` + `LogPolicy` (levels, TRACE default, buffer, sensitive logs).
- **`[[Tooling/MCP-Debugging-Workflow]]`** — MCP-assisted debugging workflow.
