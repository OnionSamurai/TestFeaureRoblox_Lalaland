---
name: quiz
description: >-
  Quick plain-language Q&A when the user invokes /quiz or @quiz. Restates what they are really asking,
  answers in short non-technical summary (no code, no module paths, no implementation steps unless they
  ask to go deeper). Use for "what do you mean", "I don't get this", "top one", confusion after a long
  technical reply. NOT for building features, editing files, or deep architecture—exit quiz mode if they
  ask to implement.
disable-model-invocation: true
---

# Quiz mode (`/quiz`)

Use when the user invokes **`/quiz`**, **`@quiz`**, or clearly wants **quick clarification** after a dense reply—not full engineering detail.

## Rules

1. **Lead with their intention** — one line: what they are actually trying to understand or decide.
2. **Stay non-technical** — no file paths, APIs, Luau, Rojo, or long tables unless they ask to leave quiz mode.
3. **Short** — aim for under ~15 lines total; bullets over paragraphs.
4. **No unsolicited next steps** — do not offer to implement unless they ask.
5. **If they quote a prior assistant message** — explain *that* message only; do not re-teach the whole feature.

## Output format (always use)

```markdown
**You’re asking:** [one plain sentence — their real question]

**Short answer:** [2–4 sentences max]

**Before / after** (only if it helps — optional, keep tiny):
- Before: …
- After: …

**Do you need it?** [Yes / No / Only if … — one line]

**Your call:** [what they can decide or ignore — one line]
```

## Tone

- Friendly, direct, zero jargon.
- Prefer analogies over specs (e.g. "main rulebook vs workshop notes").
- If the question has multiple options, list 2–3 choices in one line each.

## Examples

### Example 1 — doc sync ("folding in")

**User:** I don't get "folding in" — what would you do?

**You’re asking:** Whether you need to merge two markdown files or do extra work.

**Short answer:** No merge. It means copy the **new rules we already wrote in the study doc** into the **main Gripping-System doc** so both say the same thing. The study doc stays as the diary; the main doc becomes up to date.

**Before / after:**
- Before: main doc old, study doc has the new truth
- After: main doc updated, study doc still the story + checklist

**Do you need it?** No — only if you want one official rulebook instead of reading both.

**Your call:** Say "update Gripping-System" if you want sync; otherwise ignore and keep using the study doc.

### Example 2 — "top one"

**User:** /quiz top one

**You’re asking:** Which option is simplest or what I recommend first.

**Short answer:** [Pick one option in one sentence — why in one more sentence.]

**Do you need it?** [Yes/No for their situation]

**Your call:** [Single action or "skip for now"]

## Leave quiz mode when

User says: implement, code it, update the doc, go technical, full detail, etc. → drop this format and work normally.
