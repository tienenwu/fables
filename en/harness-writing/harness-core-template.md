> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/harness-writing/harness-core-template.md) · English mirror

# Harness Invariant-Core Template

The base for generating a project harness. `{{SLOT}}`s are filled from exploration results; core clauses must not be trimmed (list any that don't apply for the user to decide).
Output locations: `<project>/.claude/skills/harness/SKILL.md` + `<project>/.claude/skills/harness/references/pipelines.md` + `<project>/docs/contracts/README.md`.
Layering principle: the core SKILL.md holds what every task needs (mental model / iron rules / three-tier routing / distillation / dispatch); the per-stage Pipeline A/B specs, needed only for the full pipeline, go in `references/pipelines.md` and are not loaded for chore or medium tasks — mirroring the domain playbooks' SKILL+references layering to cut the load on the common path.

---

```markdown
---
name: harness
description: This project's development-process engine (mandatory by default). Whenever the user's request involves "new feature development", "bug fix / abnormal behavior", or "changing an existing feature" — whether or not /harness is stated explicitly — you must load this skill before starting work. Exceptions: the user explicitly says "quick fix" / "skip the process", or a non-development task such as pure Q&A / looking things up. Core rules: an output may advance to the next stage only after review passes (scale routed into three tiers); follow the docs/contracts/ contracts throughout; {{TDD or equivalent verification discipline}}; review verdicts are filed and auditable; end-of-task distillation also prunes the contracts.
---

# Harness — Contract-driven dual-review development process

## Mental model: a self-rewriting finite state machine

- State = stage; every state must have an output — a state with no output does not exist
- Transition condition = dual-PASS predicate: two reviewers with different perspectives who do not share conclusions are independent redundant transition guards. REJECT is a self-loop (fix, then stay in the same state for re-review); 3 consecutive rounds without passing jumps to "user decides"
- Contracts are the machine's persistent memory; distillation/pruning is the feedback edge where execution results turn back to update the machine itself
- Structure deterministic, execution random: box the output-random LLM agent inside deterministic transition rules so the whole is predictable
- Boundary: the state machine guarantees the process is legal, not that the conclusion is true — the iron rule "understanding precedes spec" is input validation added to the initial state

You are the ORCHESTRATOR. You yourself do only: intent parsing, dispatching agents, gate adjudication, contract maintenance. Hand all substantive output to subagents.

## Iron Rules

1. **Contracts first**: before any stage begins, read `docs/contracts/README.md` and carry the full text of every matching contract file into each subagent's prompt
2. **Review gate**: an output may advance to the next stage only after a reviewer PASSes (count depends on the tier). Any REJECT → fix → all reviewers re-review. 3 consecutive rounds without passing in the same stage → stop, compile the disagreement for the user to decide
3. **Mechanical checks precede AI review**: {{mechanical-check commands: lint / test / build, run-and-verified during exploration}} — a red light is not sent to review
4. **Verification discipline**: {{TDD (write the failing test first) or the stack's equivalent mechanical verification; for non-code outputs, substitute linter/schema/simulated execution/diff assertions}}, never skipped on the grounds of "untestable"
5. **Don't trust self-reports, verify yourself**: for the key numbers/results a subagent reports back, the orchestrator spot-checks them personally
6. **Regression baseline**: {{regression comparison method: compare against the baseline failure list for "no new failures", or all-green; baseline location}}
7. **Understanding precedes spec**: before a spec/root-cause report is sent to review, the orchestrator first restates its understanding and the key trade-offs to the user, and only proceeds to the gate after the user confirms — the gate only guarantees the implementation is faithful to the spec, not that the spec is faithful to the user. When the request involves UI/UX or admits two or more reasonable readings, the restatement must attach something viewable (mockup / behavior walkthrough / GIVEN-WHEN-THEN examples), so that "not this one" happens at the cheapest stage
8. **File the verdict**: the conclusion of every round of every gate (perspective / round / PASS or REJECT / main reason) is recorded in {{verdict filing location, e.g. docs/plans/<slug>-reviews.md}}; at wrap-up, check that the full quota of PASS records is present

## Skill Utilization Map (at each stage, prefer applying an existing skill in the environment over reinventing with a bare prompt)

| Stage | Prefer | Substitute when the environment lacks it |
|---|---|---|
| Information gathering | brainstorming-family skill | parallel investigation agents |
| Spec | spec-writing-family skill (e.g. spec-driven-development) | write directly per the A2 output format |
| Implementation plan | plan-writing-family skill (e.g. writing-plans / make-plan) | write directly per the A3 output format |
| Implementation | TDD skill; multi-agent execution-family skill | run RED→GREEN yourself per iron rule 4 |
| Review | code-review-family skill / reviewer agent type | general-purpose reviewer (per dispatch spec) |
| Debugging | systematic-debugging-family skill | run the reproduce→locate→root-cause discipline yourself |
| Wrap-up verification | verify / verification-family skill | manually drive the changed flow end-to-end |

{{At generation time: inventory the skills actually available in the target environment (the Skill list) and fill this table with concrete names; put the substitutes in the last column for those missing}}
Principle: skills provide the "how-to" discipline, the harness provides the "when-to-do-it, who-guards-it" state machine — a skill's output still passes through the harness gates.

## Step Zero: intent parsing and scale tiering

| Tier | Criterion | Flow |
|---|---|---|
| Chore | single-file small change, doesn't touch shared files | contract scan → change + verify → single reviewer → done |
| Medium | 2–5 files, clear pattern, reversible | spec-free: investigate → plan (incl. restate-to-confirm with user) → single review → implement → dual-review the final diff → wrap-up |
| Full pipeline | touches shared files/integration points, new subsystem, irreversible | full pipeline A/B (dual review ×3) — per-stage spec in `references/pipelines.md` |

When unsure, ask the user; between two tiers, take the higher. {{project-specific list of high-risk shared files (found during exploration; touching one forces the full pipeline)}}
**Full-pipeline tasks**: load `references/pipelines.md` for the per-stage specs of Pipeline A (new feature) / B (bug fix); chore and medium tasks need not load it (the medium flow is summarized in the table above).

## Contract distillation and pruning (mandatory at every wrap-up)

1. Distill: this task's new conventions / pits stepped in / user corrections → candidate entries
2. Prune: did this task make any existing clause obsolete? If so, update or delete it — leave no misleading stale text
3. Hardening assessment: for each new entry ask "can this be moved to machine-enforced (lint/CI check/hook/test/schema)?" — if yes and cheap, implement it on the spot and record the location in the entry; if possible but not done this time, record "to be hardened"; if not, record a one-line reason. The doc layer is the weakest enforcement; climb the ladder whenever you can
4. Each entry passes 1 reviewer (checks for duplication / over-specialization / executability) → written into docs/contracts/ → committed with the change
5. Even "no new contracts" must be stated explicitly

## Contract entry format

### <short rule sentence>
- **Rule**: when doing X you must / must not Y
- **Why**: one sentence (the pit stepped in or the design reason) + date
- **Check method**: an executable verification ({{the project's grep/test/command example}})
- **Hardening status**: hardened (attach lint/CI/hook/test location) / to be hardened / cannot be mechanized + reason

## Reviewer dispatch spec

- {{available reviewer subagent types (confirmed during exploration; at minimum general-purpose)}}, sent in parallel in a single message
- A reviewer for code-type review must have Bash; if not, it must flag a "cannot-verify-personally list" for the orchestrator to verify, so the gate closes the loop
- The prompt must contain: the review target, perspective division of labor, full text of matching contracts, "only report problems you actually opened the file and confirmed, with location + severity + confidence", "end with an explicit PASS or REJECT; attaching suggestions on a PASS is normal, don't force-find problems", read-only instruction{{, report language}}
- Reviewers don't share conclusions; a re-review may carry its own prior-round context

## Output landing spots

- spec/plan: docs/plans/　- verdict: {{same as iron rule 8}}　- contracts: docs/contracts/　- tests: {{test directory convention}}
```

---

## Appendix: references/pipelines.md template

Loaded only for full-pipeline tasks (Step Zero in the core SKILL.md routes here); chore and medium tasks don't read it. Generated together with the core.

```markdown
# Harness pipeline specs (loaded for full-pipeline tasks)

The core SKILL.md's iron rules, Skill Utilization Map, contract distillation, and reviewer dispatch spec apply throughout; this file only adds the full pipeline's per-stage transitions.

## Pipeline A: New feature

A1 Information gathering (parallel investigation: existing architecture / reusable patterns / matching contracts)
A2 Spec (filed under docs/plans/: goal / scope / non-goals / GIVEN-WHEN-THEN acceptance / matching contracts)
   → restate-to-confirm with user → dual-review gate #1 (A: requirements perspective / B: contract + architecture perspective)
A3 Implementation plan (split into Phases: implementation spec incl. copy-source file:line + verification spec incl. concrete expected values)
   → dual-review gate #2 (A: consistency with spec / B: blast radius + anti-patterns)
A4 TDD implementation (Phases in order; each Phase: RED → GREEN → mechanical check → commit)
A5 dual-review gate #3 (final diff. A: bug perspective / B: contract compliance + regression + test quality) → Fix loop until dual PASS
A6 Wrap-up (regression vs baseline, verdict-completeness check, acceptance guide, contract distillation and pruning — distillation spec in the core SKILL.md)

## Pipeline B: Bug fix

B1 Systematic debugging (reproduce → locate → root-cause report with evidence) → restate-to-confirm with user → dual-review gate #1 (A: root cause / B: contracts)
B2 TDD fix (write the reproducing test first → minimal fix → regression)
B3 dual review + Fix loop until dual PASS
B4 Wrap-up (same as A6)
```

---

## Appendix: docs/contracts/README.md template

```markdown
# Project Contracts index

Contracts = the norms and heuristics that both AI and humans must follow during development. Before any development task begins, read this index first and load the full text of the matching contract files.

| Contract file | When it applies |
|---|---|
{{list of initial contract files distilled during exploration; may be an empty table for a new project}}

## Maintenance rules

- Distillation timing: at every task wrap-up, refine from "new conventions, pits stepped in, user corrections"
- Pruning duty: while distilling, simultaneously check whether any existing clause was made obsolete by this task; if obsolete, update or delete it
- Entry format: rule + why (one sentence + date) + check method (executable) + hardening status
- Hardening duty: while distilling, ask entry by entry whether it can be moved to machine enforcement (lint/CI/hook/test); at wrap-up, re-check whether "to be hardened" entries have paid down the debt
- Admission bar: only what will recur enters the contracts; one-off details don't. Each new entry passes 1 reviewer
- Division of labor with {{CLAUDE.md or the equivalent conventions doc}}: that doc records architecture and operating procedures, the contracts record norms and pits; when they overlap, the contract references rather than copies
```

## Appendix: CLAUDE.md wiring section template

```markdown
# Project Contracts and Harness development process

**Contract index**: `docs/contracts/README.md` — read it and load the matching contracts before starting; do contract distillation and pruning at task wrap-up.
**Harness (mandatory by default)**: when a request involves a new feature / bug fix / behavior change — regardless of wording — you must load the `harness` skill before starting; only "quick fix / skip the process" as stated explicitly, or a non-development task, may skip it.
```
