---
name: idea-tradeoff
description: >-
  [Product / scope] Converts completed idea-refiner output into implementation strategy: tradeoff class,
  v1 boundaries, and a v1→v2 upgrade map. Use when the user asks for tradeoffs, cheaper v1, phased delivery;
  keywords tradeoff, v1 scope, workaround, upgrade path; still grounded in `Devlog/Kit/Feature/CoreLog/Idearefiner.md`.
  NOT for first-pass idea polishing—default to idea-refiner first unless analysis is already finished or the
  user demands tradeoffs immediately. Invoke via @idea-tradeoff or explicit naming.
disable-model-invocation: true
---

# Idea Tradeoff Skill

Use this skill when the user asks:
- "what is the lower-cost version?"
- "choose tradeoff for v1"
- "simplify or workaround?"
- "give v1/v1.5/v2 plan"

Primary source framework:
- `Devlog/Kit/Feature/CoreLog/Idearefiner.md` (section 9+)

## Required input

Use this skill only when you already have:
- identity/depth/clarity view
- cost and risk notes
- top failure modes

If missing, first run:
- `@idea-refiner`

## Required workflow

1. Classify solution type:
   - Idea Simplification / Workaround / Tradeoff Mix / Function-Combine Method
2. Define v1 boundary:
   - Must keep, must cut, acceptable loss, safety requirements
3. Build upgrade map:
   - v1 -> v1.5 -> v2 with workload and unlock conditions
4. Decide:
   - Keep / Iterate / Cut

## Scope guard

This skill does:
- implementation tradeoff framing
- scoped roadmap and decision output

This skill does NOT do:
- full idea diagnosis from scratch
- replacing section 1-8 analysis

## Output format (always use)

```markdown
Feature:

Input snapshot:
- Identity:
- Depth:
- Clarity:
- Cost/Risk:

Classification:
- Primary type:
- Secondary type:

v1 boundary:
- Must keep:
- Must cut:
- Acceptable loss:
- Release safety:

Upgrade map:
- v1:
- v1.5:
- v2:

Decision:
- Keep / Iterate / Cut:
- Why:
```

## Guardrails

- Prioritize stable, readable v1 over deep simulation.
- Do not output vague "it depends"; choose a primary type.
- Never approve build scope without explicit v1 boundary.
