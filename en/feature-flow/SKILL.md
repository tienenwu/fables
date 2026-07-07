---
name: feature-flow
description: Full spec-driven workflow for substantial features or refactors that span multiple files/modules. Combines OpenSpec's propose→apply→archive pipeline with agent-skills' planning, TDD, incremental implementation, and multi-axis review. Produces spec/design/tasks artifacts, drives a review-fix loop, and ends with shipping verification. Use when the change is non-trivial, touches multiple layers, or involves architectural decisions.
metadata:
  version: "1.1"
---

> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/feature-flow/SKILL.md) · English mirror

# feature-flow — the full spec-driven feature development workflow

Fuses **OpenSpec's change lifecycle** with **agent-skills' engineering discipline**. For changes "worth leaving a decision record behind": new features, cross-module refactors, API design, data migrations.

## When to use

✅ Fits: a new feature spanning 3+ files or introducing a new module / changing a public API or shared component interface / requiring architectural decisions (state management, data flow, caching strategy, auth) / data migration or schema change / a refactor that touches multiple call sites / estimated effort > half a day.

❌ Does not fit: a small change → `quick-fix`; an idea not yet formed → start with `openspec-explore` or `superpowers:brainstorming`.

Real-run routing table (including "3+ files but no architectural decision → quick-fix" and over-engineering warning signs): see `references/lessons.md`.

## The six-stage flow (strictly in order; each stage has a checkpoint)

```
┌──────────┐ ┌──────────┐ ┌──────────┐ ┌─────────────┐ ┌──────────┐ ┌──────────┐
│ 1. Spec  │→│ 2. Design│→│ 3. Tasks │→│4. Implement │→│ 5. Review│→│ 6. Ship  │
│  (Why)   │ │  (How)   │ │ (Break)  │ │ (TDD loop)  │ │ (5-axis) │ │ (Verify) │
└──────────┘ └──────────┘ └──────────┘ └─────────────┘ └──────────┘ └──────────┘
     ▲______________________________________________________│
                   Review-fix loop: Stage 5 fails → back to Stage 4
```

Artifact location: `proposal.md` / `design.md` / `tasks.md` / `review.md` / `shipping.md` under `specs/changes/<YYYY-MM-DD>-<kebab-change-name>/` (full text of all five templates in `references/artifact-templates.md`). If the project already has OpenSpec `openspec/changes/` or a similar directory, **reuse it first**. After merge, move to `specs/changes/archive/`.

## Stage 1 — Spec (Why & What)

- Goal: before touching anything, put the Why and the acceptance criteria in black and white. Produces `proposal.md` (Why / What in-out scope / Acceptance Criteria / Risks & Assumptions).
- **Checkpoint ✅**: proceed to Stage 2 only after the user confirms proposal.md. Use `AskUserQuestion` to clear up ambiguities.
- **Prototype first**: when the requirement involves UI/UX or admits two or more reasonable readings, the proposal must attach something viewable (ASCII mockup / behavior walkthrough / annotated screenshot) so the user nods at the real thing rather than at prose — the earlier "that's not it" happens, the cheaper it is.

## Stage 2 — Design (How)

- Goal: decide the technical path and leave a record of the trade-offs. Produces `design.md` (Architecture / Key Decisions table / Interfaces / Migration / Test Strategy).
- General points (adjust per project): i18n management of new strings and locale completeness / theme and dark mode / component reuse and shared directories / rate limits, error handling, and offline behavior of external dependencies / data-layer schema migration and backward compatibility / platform differences (iOS/Android/Web/Desktop).
- If the project has a CLAUDE.md / AGENTS.md, cross-check against it for the rules (naming, forbidden APIs, release process, etc.).
- **Checkpoint ✅**: the user reviews the design trade-offs, especially the Key Decisions table.

## Stage 3 — Tasks (breakdown and ordering)

- Goal: break the Design into small tasks that are **independently verifiable and independently committable**. Produces `tasks.md` (dependency order + parallelizable groups).
- Breakdown principles: each task < 2h / each task has explicit acceptance (a test or observable behavior) / mark dependencies, mark parallel where possible / scaffolding foundation layer first, then feature layer, polish last.
- **Checkpoint ✅**: the user confirms granularity and ordering.

## Stage 4 — Implement (incremental TDD)

Run the full TDD micro-loop for each task:

```
1. Create or switch to the feature branch
2. Write a failing test → run it, see red
3. Write the minimal implementation → run it, see green
4. Refactor (if needed) → tests still green
5. Static checks (linter / type check) clean
6. Check off the checkbox in tasks.md
7. Commit (message including the why) → move to the next task
```

- General rules: new strings go into the i18n resource files (all locales complete); UI-only changes that cannot be tested automatically → note "manual verification" in tasks.md and actually test in Stage 6; conform to the project's existing style and tooling.
- **Forbidden**: changing every task in one go before committing / skipping a test with "I'll add it later" / touching files outside tasks.md (found something missing → go back to Stage 3 and add a task, never sneak it in).
- Parallelization: within the same Parallelizable Group, use `superpowers:dispatching-parallel-agents` or `superpowers:subagent-driven-development`.

## Stage 5 — Review (5-axis review + fix loop)

- Produces `review.md`: five axes — Correctness / Readability / Architecture (does it match design.md; are deviations justified) / Security (OWASP Top 10) / Performance — plus an Acceptance Criteria checklist (each item with evidence attached).
- **Review-fix loop**: handle each Action back in Stage 4 as an independent commit; after handling, run Stage 5 again, until **Actions are empty** and **all AC are checked off**; stuck 3+ rounds with major issues still open → fall back to Stage 2 and re-examine the Design.
- **Do not skip the independent review** (measured: high value, low cost): dispatch a `code-reviewer` subagent, give it full context (spec / design / list of changed files / commit hashes), not just the diff. 🔴 must-fix: handle immediately; 🟡: assess whether to fix this round or defer.
- **Checkpoint ✅**: all Actions closed, all AC checked off.

## Stage 6 — Ship (verification and delivery)

- Goal: evidence before assertion — do not say "it should work". Produces `shipping.md` (Pre-flight / Manual verification log / Rollout / Post-ship archiving and monitoring).
- Stage 6 is a real fix loop, not a checkbox: a UI/UX feature is expected to surface 2–5 visual/interaction bugs on a real device that go back to Stage 4 — this is part of the process, not a failure. Real-device testing matters more than widget tests (theme application, component crowding, animation timing, platform differences, permission dialogs — tests catch none of these).
- **Forbidden**: pushing / merging / deploying without explicit user authorization (the authorization scope is limited to that one time, not extrapolated) / declaring done without human-eye real testing / substituting "CI green" for functional correctness.
- **Checkpoint ✅**: merge / push only after explicit user authorization. After merge, archive to `archive/`.

## Red flags and emergency stops

In the following situations, **stop immediately** and report to the user:
- A Design assumption is contradicted during Implement → back to Stage 2
- Task granularity is clearly wrong (one task opens 10+ files) → back to Stage 3
- Review finds an AC cannot be met → back to Stage 1 to adjust scope
- An existing bug outside scope is encountered → record it but **do not fix**; open a separate `quick-fix`
- An external dependency / API does not match the assumption → back to Stage 2 to redesign

## References index

| File | When to read |
|------|--------------|
| `references/artifact-templates.md` | When producing each stage's file — full text of all five templates: proposal / design / tasks / review / shipping |
| `references/lessons.md` | When unsure how to route at kickoff, when the design gets overturned by the fix loop, when writing spec docs and grabbing the essentials, when combining with other skills — real-run lessons learned |
