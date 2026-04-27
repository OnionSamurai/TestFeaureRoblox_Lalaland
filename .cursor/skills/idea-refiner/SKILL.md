---
name: idea-refiner-core
description: Run core idea refinement using sections 1-8 (purpose to success criteria) and a quick scorecard, without selecting implementation tradeoffs. Use when user asks to refine core concept quality, clarity, and value before scope decisions.
---

# Idea Refiner Core Skill

Use this skill when the user asks questions like:
- "is this feature worth it?"
- "refine this core idea"
- "does this idea have real depth?"
- "is this core concept clear and necessary?"

Primary source framework:
- `Devlog/Feature/CoreLog/Idearefiner.md`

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
- `idea-tradeoff-decider`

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
- If analysis is mature, explicitly recommend running `idea-tradeoff-decider`.
