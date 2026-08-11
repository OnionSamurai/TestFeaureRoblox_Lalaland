---
title: "Refine Idea — Questioning Framework"
date: 2026-05-05
feature_area: core-log
doc_type: design
status: active
tags:
  - devlog/feature
  - devlog/core-log
packages: []
related:
  - "[[Feature/Game-Features-Package-Map]]"
  - "[[Tooling/package-docs/PACKAGES_OVERVIEW]]"
  - "[[Guideline/Feature-Package-Devlog-Organization]]"
  - "[[Feature/README]]"
---
## Packages in use

> [!note]- This note
> **Why:** Refinement framework — no runtime packages.

Index: **`[[Feature/Game-Features-Package-Map]]`**

# Refine Idea — Questioning Framework

Purpose: a reusable questioning sequence to pressure-test feature ideas, expose tradeoffs early, and reduce "cool idea bias" before implementation.

---

## 1) Purpose Check (Why this exists)

1. What player fantasy does this idea protect?
2. If we remove this idea, what experience becomes impossible?
3. Is this core identity or optional flavor?

Gate: if purpose is unclear, stop here and rewrite the idea statement.

---

## 2) Value Check (What depth it adds)

1. What meaningful decisions does this create per encounter/session?
2. Are those decisions frequent enough to matter?
3. Does this add strategy, or only more numbers/micromanagement?

Gate: if value is mostly stat inflation, redesign before building.

---

## 3) Cost Check (What complexity it introduces)

1. What new systems are required (logic, UI, VFX, data, QA)?
2. Which edge cases become mandatory to support?
3. What maintenance cost appears for each new content drop?

Gate: list exact ownership (engineering/design/art/QA) before approval.

---

## 4) Failure Check (How this can hurt the game)

1. What are the top player frustration scenarios?
2. What are the top developer pain points?
3. How can this create balance collapse or stale meta?

Gate: define at least 2 mitigation rules per major failure mode.

---

## 5) Alternative Check (Can we get 80% value cheaper?)

1. What is the smallest v1 that keeps core value?
2. What can be fixed-rule instead of dynamic simulation?
3. What can be deferred to v2 without breaking fantasy?

Gate: choose the minimum viable version first.

---

## 6) Feasibility Check (Can we actually ship it?)

1. Do we have enough engineering bandwidth this milestone?
2. Do we have enough animation/VFX/UI support?
3. Can QA realistically cover state combinations in time?

Gate: if team capacity is not real, reduce scope now.

---

## 7) Rollout Check (How to de-risk)

1. What is the smallest playable prototype target?
2. What telemetry validates success/failure?
3. What fallback/kill switch exists if live behavior is unstable?

Gate: no rollout without observability and rollback path.

---

## 8) Success Criteria (Keep, iterate, or cut)

1. Which player metrics should improve? (retention, clarity, build diversity)
2. Which production metrics must remain acceptable? (bug rate, tuning time)
3. What threshold means keep, iterate, or remove?

Gate: define decision thresholds before launch.

---

## Quick Scorecard (1-5)

- Identity fit
- Strategic depth
- Player clarity
- Engineering cost (reverse score: high cost = low score)
- Content cost (reverse score)
- QA risk (reverse score)
- Scalability for future content

Interpretation:
- Keep: high identity + depth, manageable cost/risk
- Prototype: strong identity, uncertain execution
- Cut/Simplify: weak identity, high cost

---

## Recommended Discussion Sequence

1. Purpose
2. Value
3. Cost
4. Failure
5. Alternatives
6. Feasibility
7. Rollout
8. Success criteria + scorecard decision

This sequence forces tradeoffs early and prevents implementation drift.

---

## 9) Post-Refiner Tradeoff Skill

Purpose: a lightweight skill/tool to convert section 1-8 analysis into a build decision that fits current team capacity.

When to run:
1. after section 1-8 is complete,
2. when team asks "how do we implement this with sensible cost?",
3. when full feature scope is too heavy for current milestone.

Inputs required from section 1-8:
- Identity Fit score
- Strategic Depth score
- Player Clarity score
- Engineering/Content/QA risk notes
- Top failure modes and mitigations

Output expected:
- one selected tradeoff type,
- v1 boundary (in/out of scope),
- upgrade path to v2+,
- keep/iterate/cut recommendation.

---

### Skill Step A) Classify the solution type

Choose one primary type and optional secondary type.

1. **Idea Simplification**  
   Keep core fantasy/value, remove expensive simulation details.

2. **Workaround**  
   Temporary unblock method; must include replacement trigger.

3. **Tradeoff Mix** (default)  
   Keep selected depth while cutting high-cost complexity.

4. **Function-Combine Method**  
   Merge overlapping systems into one source of truth.

Rule:
- If identity is high but cost/risk is high, prefer **Idea Simplification** or **Tradeoff Mix**.
- If deadline is blocked by architecture debt, use **Workaround** with strict exit condition.
- If two systems duplicate states/fail conditions, apply **Function-Combine Method**.

---

### Skill Step B) Define v1 boundaries

Fill this before implementation:
- Must keep (core value):
- Must cut (cost drivers):
- Acceptable loss:
- Non-negotiable clarity requirements:
- Release safety requirements:

Rule:
- v1 must preserve identity and readability, even if depth is reduced.

---

### Skill Step C) Create upgrade map

Write a simple ladder:
1. v1 (ship now)
2. v1.5 (stability + clarity improvements)
3. v2 (deeper mechanics restored)

For each level include:
- new capability,
- required workload (logic/UI/VFX/data/QA),
- unlock condition (metric or milestone).

---

### Skill Step D) Decide and commit

Final decision format:
- Primary type:
- Secondary type:
- v1 name:
- Keep / Iterate / Cut:
- Rationale (3 bullets max):

Decision guardrail:
- Do not approve implementation if v1 boundaries and upgrade map are missing.

---

## 10) Skill Template (copy and fill)

Feature:

Section 1-8 snapshot:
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

Upgrade map:
- v1:
- v1.5:
- v2:

Decision:
- Keep / Iterate / Cut:
- Why:

---

## 11) Example Run — Summon HP + Targeting

Feature:
- Summon survivability and target behavior in battle loop.

Section 1-8 snapshot:
- Identity: high (summoner fantasy depends on it)
- Depth: medium-high
- Clarity risk: medium
- Cost/Risk: high for full multi-entity simulation

Classification:
- Primary type: **Idea Simplification**
- Secondary type: **Tradeoff Mix**
- Pattern: **Function-Combine Method**

v1 boundary:
- Must keep: summon protection fantasy and tactical response timing
- Must cut: full independent summon HP/death/retarget simulation
- Acceptable loss: less independent summon-entity behavior

Upgrade map:
- v1: Linked Vitality (single true life pool + summon protection layer)
- v1.5: readability upgrades (telegraphs, clearer UI labels, better combat logs)
- v2: selective independent summon mechanics in high-tier content only

Decision:
- **Keep (simplified v1)**
- Why:
  - preserves identity,
  - reduces implementation and QA burden,
  - keeps future expansion path open.
