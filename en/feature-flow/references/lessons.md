> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/feature-flow/references/lessons.md) · English mirror

# feature-flow real-run lessons and skill pairing (real-run lessons learned)

## When feature-flow is truly worth it, and when to use quick-fix

| Signal | Recommended flow |
|--------|------------------|
| 1-3 files + pure UI / copy / config change | **quick-fix** |
| 3+ files but **no** architectural decision, no API change, **just** multi-file coordination | **quick-fix** (plus a short verbal design) |
| Touches a public API / shared component interface / crosses layers / data migration | **feature-flow** |
| Estimated > half a day + you want a decision record for your future self | **feature-flow** |

**Warning sign: feature-flow tends to over-engineer medium-scale UI features.** If by Stage 2 design you can't write 3 or more Key Decisions, consider downgrading to quick-fix.

## The Design getting overturned by the fix loop is normal, not a failure

Overturning a Stage 2 design decision during implementation / real-device testing **will happen**, and is often a good thing (paper can't deduce the truth). How to handle it:
- **Do not** go back and rewrite the whole design.md (sunk-cost trap)
- Append an "**Implementation deviation record**" section at the end of design.md, noting which decision was overturned at which stage, and why
- The fix-loop section of review.md references that deviation in sync
- Next design phase, mark the parts you can't pin down explicitly under "Risks / Assumptions" and let the fix loop feed back

## The Stage 5 independent reviewer is high value, low cost

**Do not skip it.** In practice it often catches hidden bugs you can't see yourself (e.g. two permission APIs coexisting, a state race during async).
- Use the Agent tool to dispatch an `agent-skills:code-reviewer` or `code-review:code-reviewer` subagent
- Give the reviewer full context (spec / design / list of changed files / commit hashes), not just the diff
- The reviewer's 🔴 must-fix items: handle immediately; 🟡 should-fix: assess then decide fix this round or defer

## Stage 6 is a real fix loop, not a checkbox

A UI / UX feature is **never truly done** until it runs on a real device (or hot reload). Expect Stage 6 to surface 2–5 visual/interaction bugs that trigger a fix loop back to Stage 4. Treat this as part of the process, not a failure.

Real-device testing **matters more than writing widget tests**. Widget tests confirm component render and callbacks; only a real device reveals:
- Whether colors apply the theme (easily missed)
- Card height / crowding of adjacent components
- Animation timing / haptic feedback
- iOS / Android platform differences
- The permission dialog flow on a real device

## The real value of spec files is the "why", not the "what was done"

Files archived to `specs/changes/archive/`, reviewed three months later:
- The **Why** and **Acceptance Criteria** in proposal.md are still useful
- The **Key Decisions table** in design.md (with rationale) is still useful
- The **bugs the independent reviewer caught** in review.md still carry a lesson
- tasks.md / implementation details → the code speaks for itself; docs drift out of accuracy easily

When writing docs, weight the first three categories; the last can be brief.

## Platform conventions beat generic design

Before implementing, first scan for **whether same-nature pages already have an existing pattern** (e.g. an icon-action component pattern already present on an adjacent screen). Aligning with an existing pattern beats inventing. The Architecture section of design.md must explicitly list "which existing elements it aligns with".

## The hard rule: no push, no merge, no deploy

No matter how automated the flow, the final push / merge / deploy **must** wait for explicit user authorization. The authorization scope is limited to that one time, not extrapolated (the user saying "push this" does not mean push is auto-allowed forever after).

## Relationship to other skills

| Stage/situation | Skill to pair with |
|-----------------|--------------------|
| Idea not yet formed | `openspec-explore` / `superpowers:brainstorming` |
| Stage 1 Spec | `agent-skills:spec-driven-development` |
| Stage 2 Design | `agent-skills:api-and-interface-design` |
| Stage 3 Tasks | `agent-skills:planning-and-task-breakdown` / `superpowers:writing-plans` |
| Stage 4 Implement | `agent-skills:test-driven-development` / `agent-skills:incremental-implementation` / `superpowers:subagent-driven-development` |
| Stage 4 debugging | `agent-skills:debugging-and-error-recovery` / `superpowers:systematic-debugging` |
| Stage 5 Review | `agent-skills:code-review-and-quality` / `code-review:code-review` / `superpowers:requesting-code-review` |
| Stage 6 Ship | `agent-skills:shipping-and-launch` / `superpowers:finishing-a-development-branch` / `superpowers:verification-before-completion` |
| Scope narrowed | downgrade to `quick-fix` |

This skill effectively chains `openspec-propose` + `openspec-apply-change` + `openspec-archive-change` into a single disciplined flow, folding in agent-skills' engineering standards.
