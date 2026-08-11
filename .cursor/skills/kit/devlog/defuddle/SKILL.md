---
name: defuddle
description: >-
  [Web fetch] Extracts clean Markdown from HTML documentation and articles using the Defuddle CLI,
  stripping navigation and clutter to save tokens. Use when the user provides an http(s) URL to analyze
  or read (docs sites, blogs, articles); keywords URL, scrape, readability, defuddle. Paths: none.
  NOT for URLs ending in .md or other raw-Markdown-only sources—use WebFetch. NOT when the user pasted
  Markdown with no fetchable URL.
---

# Defuddle

Use Defuddle CLI to extract clean readable content from web pages. Prefer over WebFetch for standard web pages — it removes navigation, ads, and clutter, reducing token usage.

If not installed: `npm install -g defuddle`

## Usage

Always use `--md` for markdown output:

```bash
defuddle parse <url> --md
```

Save to file:

```bash
defuddle parse <url> --md -o content.md
```

Extract specific metadata:

```bash
defuddle parse <url> -p title
defuddle parse <url> -p description
defuddle parse <url> -p domain
```

## Output formats

| Flag | Format |
|------|--------|
| `--md` | Markdown (default choice) |
| `--json` | JSON with both HTML and markdown |
| (none) | HTML |
| `-p <name>` | Specific metadata property |
