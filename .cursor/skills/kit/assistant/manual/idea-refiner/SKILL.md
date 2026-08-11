---
name: idea-refiner
description: >-
  [Product / design thinking] Runs sections 1–8 idea refinement (purpose through success criteria) with
  a quick scorecard and omits implementation tradeoffs. Use when assessing whether a core idea is
  worthwhile; keywords refine idea, feature worth it, depth, clarity; primary note `Devlog/Kit/Feature/CoreLog/Idearefiner.md`.
  NOT for v1 scope, tradeoffs, or build strategy—use idea-tradeoff after refinement unless the user explicitly
  skips ahead. NOT for generating CPM-style pitch lists—use @gameidea first, then refine.
  Invoke via @idea-refiner or clear naming; reduces accidental overlap with other skills.
disable-model-invocation: true
---

# Idea Refiner Skill

Use this skill when the user asks questions like:
- "is this feature worth it?"
- "refine this core idea"
- "does this idea have real depth?"
- "is this core concept clear and necessary?"

Primary source framework:
- `Devlog/Kit/Feature/CoreLog/Idearefiner.md`

## Required workflow

1. Run sections 1-8 from the idea refiner:
   - Purpose, Value, Cost, Failure, Alternatives, Feasibility, Rollout, Success Criteria.
2. Score quickly:
   - Identity fit, strategic depth, clarity, engineering/content/QA risk, scalability.

## Scope guard

This skill does:
- idea quality diagnosis and pressure test
- section 1-8 analysis with scorecard

This skill does NOT do:
- tradeoff type classification
- v1 boundary slicing
- v1/v1.5/v2 roadmap decisions

If user asks for implementation tradeoffs, hand off to:
- `@idea-tradeoff`

## Output format (always use)

```markdown
Feature:

Refiner result (Section 1-8):
- Purpose clarity:
- Value depth:
- Cost pressure:
- Failure risk:
- Alternatives status:
- Feasibility status:
- Rollout readiness:
- Success criteria readiness:

Quick scorecard (1-5):
- Identity fit:
- Strategic depth:
- Player clarity:
- Engineering cost (reverse):
- Content cost (reverse):
- QA risk (reverse):
- Scalability:

Decision:
- Refine More / Ready for Tradeoff:
- Why:
```

## Guardrails

- Keep output concise and diagnosis-first.
- Do not prescribe implementation slices in this skill.
- If analysis is mature, explicitly recommend running `@idea-tradeoff`.
