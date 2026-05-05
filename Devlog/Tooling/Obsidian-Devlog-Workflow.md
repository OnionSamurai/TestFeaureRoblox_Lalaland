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

## Obsidian Skills (reference)

The community **Obsidian Skills** repo (`kepano/obsidian-skills`) bundles guidance for:

- **Obsidian Markdown** — full Obsidian-flavored syntax.
- **Obsidian Bases** — structured plain-text bases where relevant.
- **JSON Canvas** — valid `.canvas` structure.

Those packs target agents that support **Agent Skills** (install via tooling like `ai-agent-skills`). **Cursor may not load that stack automatically**; the same **rules and habits** still apply here: generate OFM, properties, and Canvas as plain files in this vault, then refine locally.

---

## Practical checklist

1. Open **`Devlog/`** (or repo root) as the Obsidian vault **and** keep working in Cursor on the same repo.
2. Prefer **wikilinks + frontmatter** on notes that should connect or be filterable.
3. Use **index / MOC notes** when you want one short attachment instead of many long files.
4. After changing **Canvas** or key notes in Obsidian, **save** before asking Cursor to read or update those paths.
5. For AI in Cursor: **`@` specific files or folders** rather than relying on implicit “scan all tags.”

---

## Related

- **`[[Central-DebugLog-Architecture]]`** — central debug logging (`DebugLog` / `LogPolicy`); file: `Feature/Central-DebugLog-Architecture.md` under vault `Devlog/`.
