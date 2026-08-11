---
name: explain-code
description: >-
  Technical line-by-line explanation of code the user points at (Luau, Roblox APIs, scripts, expressions).
  Use when the user invokes /Excode, @Excode, ExplainCode, or asks to "explain this technically", "what does
  this line do", or wants the deep dive after /quiz. NOT for plain-language-only summaries (use quiz skill)
  or for implementing features unless they ask separately.
disable-model-invocation: true
---

# ExplainCode (`/Excode`)

Use when the user invokes **`/Excode`**, **`@Excode`**, **`ExplainCode`**, or wants a **technical** walkthrough of specific code—not a feature build, not a quiz-length summary.

**Pairing:** `/quiz` = short, non-technical. **`/Excode`** = technical, structured, teaches the *snippet they named*.

## Rules

1. **Scope to their snippet** — explain the quoted lines first; widen only if needed for correctness.
2. **Engine reality first** — what object/API is being touched and what assigning/calling it *does* at runtime.
3. **Decompose expressions** — operands, properties, operators; one bullet or short paragraph per meaningful piece.
4. **Geometry / behavior in words** — where things sit, what direction they face, what changes each frame.
5. **Lifecycle** — once at start, every frame, on teardown (if relevant).
6. **Without-this-code** — one line on behavior if the snippet were missing.
7. **One gotcha** — orientation, order of operations, type/camera mode, nil, race, etc.
8. **No unsolicited implementation** — do not offer to write files unless they ask.

## Output format (always use)

```markdown
## What this does

[1–3 sentences: the job of the snippet in the system]

## Prerequisites (if any)

[What must already be true — e.g. Scriptable camera, part exists]

## Line by line

[Code block with the snippet, then breakdown]

## [Optional] Two ways / variants

[Table only when comparing equivalent approaches in the snippet]

## Where this runs

[Once / loop / event — minimal example if it clarifies]

## Without this

[One sentence: before vs after]

## Gotcha

[One concrete failure mode]
```

## Tone

- Clear, teacher-like, precise — same style as a good technical blog post.
- Use **bold** for API names and domain terms on first mention.
- Code citations OK when explaining repo code (`startLine:endLine:path`).
- Tables OK for comparing two equivalent lines (e.g. `lookAt` vs `CFrame * offset`).
- Prefer complete sentences; avoid telegraphic bullet chains without explanation.

## Depth guide

| User signal | Depth |
|-------------|--------|
| Single expression | Break down every symbol |
| 2–5 lines | Per-line + how they connect |
| Whole function | Signature → blocks → return; still prioritize lines they highlighted |
| "What does X mean" | Define X, then show it in their snippet |

Stop when the snippet is fully accounted for. Do not re-teach the entire feature architecture.

## Leave ExplainCode when

User says: implement, code it, `/quiz`, keep it simple, no code — switch skill or drop the format.

## Reference example

For a full worked example of this style (Roblox camera + CFrame), see [examples.md](examples.md).
