---
name: updatedoc
description: >-
  [Obsidian vault][Documentation] Syncs `Devlog/Feature/CoreLog/**`, Sketch canvases, and tooling prose to captured
  implementation/design only after `/updatedoc`, `@updatedoc`, naming this skill, or an explicit documentation refresh
  request—not during routine coding chatter. Keywords doc parity, changelog note, Sketch update. NOT a substitute for
  shipping Luau/tests without a doc mandate; ignores body until invocation gate passes inside SKILL instructions.
disable-model-invocation: true
---

# updatedoc (feature documentation sync, opt-in only)

## Strict invocation gate (read first)

- **Do not follow this skill** unless the user clearly requests it: **`/updatedoc`**, **`@updatedoc`**, **“updatedoc skill”**, **“sync / update the feature doc”**, or an unambiguous ask to **refresh Devlog / CoreLog / Sketch notes** for the **current** feature.
- **If this file is in context but the user did not request documentation work**, **ignore** this skill and do not edit Devlog markdown for “helpful” parity—stick to the task they actually asked for.
- Obey verbatim: **don’t update doc until the user requests** (this invocation counts as the request).

Reason: Feature notes in `Devlog/` are author-owned; implementation chats should not silently rewrite them.

## When the user invokes updatedoc

1. **Scope the feature** from the conversation and any touched paths (`src/**`, `tools/studio/**`, etc.).
2. **Pick the right notes** (prefer existing over new files):
   - `Devlog/Feature/CoreLog/` for durable design / behavior specs
   - `Devlog/Sketch/` for looser UI / animation / layout scratch
   - `tools/studio/*.md` when the change is Studio layout / scrape workflow only
3. **Update content, not scope**: bring headings, behavior descriptions, and file/hierarchy references in line with **current** code or **explicitly agreed** design from the thread. Fix broken internal links and stale module paths when you touch a file.
4. **Obsidian / Devlog conventions**: if editing `Devlog/`, read and follow [obsidian-devlog-plugins/SKILL.md](../obsidian-devlog-plugins/SKILL.md) and [obsidian-markdown/SKILL.md](../obsidian-markdown/SKILL.md) for wikilinks, embeds, and image paths.
5. **Boundaries**: `Devlog/` is not Rojo-synced—do not add it to `default.project.json`. Do not expand into unrelated vault notes or drive-by rewrites outside the feature’s docs.

## When not to use

- Implementing or fixing code without a documentation request → **no** Devlog edits.
- User asked for a “quick code change” only → **no** doc pass unless they also invoke updatedoc or ask for doc sync.

## Output

- Short summary of **which files** were updated and **what** changed at a high level (no wall of diff in chat).
