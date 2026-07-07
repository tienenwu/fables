> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/feature-flow/references/artifact-templates.md) · English mirror

# feature-flow artifact templates (all five, full text)

Artifact location: `specs/changes/<YYYY-MM-DD>-<kebab-change-name>/`. During implementation, create them verbatim and fill in section by section; when a section does not apply, keep the heading and write "N/A + a one-line reason" — do not silently drop it.

## Stage 1 — proposal.md

```markdown
# <Change Name>

## Why
- Problem: the current pain point / user story
- Motivation: why now, and what happens if we don't

## What
- In scope: the feature points this change will deliver
- Out of scope: what is deliberately excluded (guards against scope creep)

## Acceptance Criteria
- [ ] Observable acceptance point 1 (concrete, verifiable)
- [ ] Observable acceptance point 2
- [ ] ...

## Risks / Assumptions
- Risks and assumed conditions
```

## Stage 2 — design.md

```markdown
# Design

## Architecture
- Data flow / component relationships (mermaid or ascii diagram)
- List of files touched (new / modified / deleted)
- Which existing elements it aligns with (an existing pattern from same-nature pages beats a generic design)

## Key Decisions
| Decision point | Candidates | Choice | Rationale |
|----------------|-----------|--------|-----------|
| ... | ... | ... | ... |

## Interfaces
- New / modified public APIs, class interfaces, data model schemas

## Migration (if any)
- Handling of old data, feature flag, rollback plan, compatibility window

## Test Strategy
- Which parts Unit / Integration / E2E / Manual each cover
- Test design for the key risk points
```

## Stage 3 — tasks.md

```markdown
# Tasks

## Dependency Order
1. [ ] T1: <task> — depends on: none — acceptance: <what counts as done>
2. [ ] T2: <task> — depends on: T1 — acceptance: ...
3. [ ] T3: <task> — depends on: T1 — acceptance: ... (parallel with T2)

## Parallelizable Groups
- Group A (after T1): T2, T3
- Group B (after T2, T3): T4
```

## Stage 5 — review.md

```markdown
# Review

## 1. Correctness
- Logic, boundary conditions, error paths
- Finding / Action

## 2. Readability
- Naming, structure, necessity of comments

## 3. Architecture
- Does it match design.md? Are deviations justified?
- Consistent with existing patterns?

## 4. Security
- Input validation, sensitive data, OWASP Top 10, permissions

## 5. Performance
- Unnecessary recomputation / rebuild, memory, I/O, database queries

## Acceptance Criteria Checklist
- [ ] Spec AC-1 verified (evidence attached: log / screenshot / test)
- [ ] Spec AC-2 verified
```

## Stage 6 — shipping.md

```markdown
# Shipping

## Pre-flight
- [ ] Static checks clean
- [ ] New tests all pass
- [ ] Existing test suite all passes
- [ ] i18n locales complete (if applicable)
- [ ] Dark mode / multi-theme real-tested (if applicable)
- [ ] Cross-platform real-tested (if applicable)

## Manual verification log
- Date / environment / version / result (evidence links attached)

## Rollout
- [ ] Merge strategy (squash / merge / rebase)
- [ ] Whether a version bump / release process is needed
- [ ] Release notes draft
- [ ] Feature flag / staged rollout / rollback plan (if applicable)

## Post-ship
- [ ] Archived to specs/changes/archive/
- [ ] Related docs updated (README / ADR / API docs)
- [ ] Monitoring metrics (error rate, performance, user behavior) observation window
```

## Review-fix loop diagram

```
Stage 4 Implement ──► Stage 5 Review
     ▲                    │
     │                    ▼
     │              Actions empty?
     │                    │
     │                 No │ Yes
     └── fix commit ◄─────┘────► Stage 6 Ship
```
