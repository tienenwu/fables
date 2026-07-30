> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/harness-writing/harness-core-template.md) · English mirror

# Harness v2.1 Invariant Core Template

Generate `.claude/skills/harness/SKILL.md`, `.claude/skills/harness/references/pipelines.md`, and `docs/contracts/README.md`. Harness is the sole orchestration source of truth; other process skills are profiles or state strategies.

Fill every `{{SLOT}}` from discovery evidence. When evidence is absent, write "unverified" plus a safe degradation path—never guess.

---

## `.claude/skills/harness/SKILL.md`

```markdown
---
name: harness
description: Use when implementing features, fixing bugs, changing behavior, migrations, releases, or any repository modification, including requests for a quick or no-process change.
---

# Harness — Risk- and Evidence-Driven Project Workflow

## Kernel and Boundary

Harness decides task risk, required states, transition evidence, stop/escalation conditions, and contract maintenance. The always-on kernel stays thin; standard/high-risk details load only after routing. Profiles choose states; adapters describe capabilities; domain playbooks decide how to work inside a state.

A state machine proves only that transitions were legal, not that conclusions are true. Every PASS connects claims to rerunnable evidence; "I reviewed it" is not evidence.

## Invariants

1. **Contracts first**: read `docs/contracts/README.md`; enforce only matching `active`/`hardened` contracts. Candidates may inform but never block.
2. **Route risk first**: choose a profile from explicit conditions before producing artifacts; do not manufacture precision with numeric totals, and file count is not the primary criterion.
3. **Mechanical checks before AI review**: {{safe, actually-run lint/test/build commands}}; red results do not enter review.
4. **Claim→Evidence**: attach a command, output, diff, or read-back to every AC/safety claim; no evidence means no PASS. Evidence is a completion condition, not a requirement to create a repository artifact every time.
5. **Verify critical results**: the orchestrator reruns or samples delegated results; never relay self-report as evidence.
6. **Regression and scope**: {{baseline and comparison method}}; prove no new failures and no out-of-scope diff.
7. **User attention budget**: ask synchronously only for costly ambiguity, irreversible choices, external side effects, factual contradictions, or missing business knowledge.
8. **One process truth**: keep persisted spec, plan, evidence, and review under `docs/plans/<slug>/`; other process docs must not create a parallel state machine.
9. **Review convergence**: only blocking findings trigger re-review; the fix-up round continues with the prior reviewer scoped to affected claims; a PASSed claim with unchanged evidence cannot be reopened; the review loop caps at two rounds, then escalates to the user.
10. **Conditional parallelism**: when a plan has at least two work packages, it must support safe delegation; serialize work with unfrozen shared contracts or overlapping writable scopes. Quick adds no artifact for parallelism.

## Capability Adapter

| Capability | Real tool/command | Limitation and safe degradation |
|---|---|---|
| Isolated writes | {{worktree/sandbox/none}} | {{how existing changes are protected}} |
| Shell/tests | {{tool}} | {{side-effect limits}} |
| Semantic reviewer | {{fresh agent/human/none}} | {{read-back fallback}} |
| Executable verifier | {{fresh agent/CI/main agent}} | {{commands that must run}} |
| Adversarial reviewer | {{other model family/security reviewer/none}} | {{residual-risk disclosure}} |
| Artifact persistence | {{write capability}} | `docs/plans/<slug>/` |

List only capabilities that really exist. If no independent reviewer can be started, never call a second self-review a double review.

## Risk Router

Always high-risk: auth/authorization, payments, destructive production-data changes, migrations, public contracts/schemas, release/deploy, outbound communication, deletion/irreversible operations, and {{project-specific paths}}.

Use Quick only when every condition below is true:

- The change can be safely rolled back.
- It does not affect a public contract, security boundary, or production resource and has no external side effect.
- There is no costly ambiguity.
- Reliable, low-cost mechanical verification exists.

Tasks that hit no absolute trigger but fail any quick condition use standard. File count describes only part of blast radius and never chooses the profile directly.

| Profile | Route | Required states |
|---|---|---|
| quick | all quick conditions hold | contract scan → implement → mechanical verify → evidence summary in the response |
| standard | not high-risk and at least one quick condition fails | load `references/pipelines.md`; investigate → short plan → implement → executable verify → semantic review when needed → close |
| high-risk | any absolute trigger | load `references/pipelines.md`; spec/design/implement/verify/necessary adversarial gate/close |

## When to Ask the User

Ask for product behavior/scope tradeoffs, costly ambiguity, public contracts/data formats, irreversible actions, outbound communication/push/deploy, and repository evidence that contradicts the user's statement.

Do not ask about naming, same-layer implementation order, or low-cost reversible internals. Decide and record the assumption in the response or plan to avoid confirmation fatigue.

## Profile Loading and Persistence

- quick: do not start an AI reviewer; include commands, exit codes, and key results in the final response, and do not create a repository artifact by default.
- standard: load `references/pipelines.md` after routing; persist only for multi-session work, handoff/audit needs, or remaining residual risk.
- high-risk: load `references/pipelines.md` after routing; persist the complete claim→evidence ledger under `docs/plans/<slug>/`.

Every required gate needs claim→evidence; a required claim without evidence cannot PASS. The detailed schema, reviewer roles, convergence rules, and artifact policy live in `references/pipelines.md`; quick does not delay implementation to load them.

A reviewer starts from a fixed bundle (diff, AC, evidence, matched contracts) but may expand read-only exploration for an explicit risk reason. Record the reason and added scope; verdicts remain bounded to task AC, contracts, safety, and regression.

Create a contract candidate only after a user correction, recurrence, incident/escaped defect, discovery of an undocumented project constraint that will affect future work, or evidence overturning an existing contract. With no trigger, create no file and do not report "no candidates."
```

---

## `.claude/skills/harness/references/pipelines.md`

```markdown
# Profile Policies

Core invariants, adapters, and risk routing apply throughout.

## Evidence Ledger and Verdict

When persistence is required, use:

~~~yaml
- claim: <AC, safety, or regression claim>
  evidence:
    type: test | command | diff | read-back | manual
    source: <command, file, CI run, or environment>
    result: <exit code plus key output/observation>
  verifier: <person or system that checked>
  residual_risk: <none or explicit>
  verdict: PASS | REJECT
~~~

Reject when a required claim lacks evidence, evidence is not rerunnable without explanation, or residual risk exceeds the profile. After a fix, rerun affected claims plus regression; when scope is unclear, default to the regression set. If one assumption fails twice, return to the prior decision point.

Finding severity: **blocking** names the AC, active/hardened contract, safety property, or regression it violates; **advisory** is style, speculative edge cases, or a better-way suggestion. Only blocking findings trigger REJECT/re-review. A finding that cannot name a violated clause is advisory.

## Reviewer Capabilities and Convergence

- Semantic: requirements, spec, contracts, architecture, and scope; standard needs it only for costly ambiguity, shared contracts, broad diffs, or verification gaps.
- Executable: reproduction, build, tests, baseline, and AC; ignores author self-report.
- Adversarial: attempts to break auth/data/public-contract/release/irreversible conclusions; enabled only for the high-risk surface actually present.

Reviewers count as independent only with different failure models and evidence paths. Without a fresh reviewer, use orchestrator execution plus fresh read-back and record "limited independence." Reviewers start from the fixed bundle and may expand read-only exploration for an explicit risk reason while recording the added scope.

Use a fresh reviewer for the initial review; after a fix, continue the same reviewer's session on the delta only. Review allows the initial round plus one re-review; blocking findings after round two escalate to the user with the ledger. A PASSed claim with unchanged evidence cannot reopen without new evidence or a related change.

## Parallelization Readiness

Enable this only when a plan contains at least two work packages; quick adds no artifact. Each execution-graph row names the work package, deliverable/AC, dependency, writable scope, validation, parallel peers, handoff, and integration owner.

- Freeze shared contracts and ownership before parallel implementation; otherwise finish that prerequisite package first.
- Each package must be independently understandable, implementable, and verifiable, while the whole plan remains executable by one agent in dependency order.
- Serialize overlapping writable scopes or work that cannot be split safely, and record the reason.
- The orchestrator owns integration, reruns cross-package verification, and performs the final scope audit; subagent self-report is not completion evidence.

## Standard Profile

1. Investigate: matching contracts, existing patterns, failed quick conditions, and verification limits.
2. Plan: record a short plan and reversible assumptions in the response or `docs/plans/<slug>/`; add an execution graph when the parallelization condition is met.
3. Implement: make the smallest change; obtain failing before evidence when feasible, or record why and define an alternative.
4. Verify: run executable checks; perform semantic review only when its trigger exists.
5. Close: evidence, regression, and scope pass; persist only when a persistence condition exists.

## High-Risk Profiles

## high-risk-feature (`feature-flow` supplies state techniques and artifact templates)

1. Discovery: existing patterns, matching contracts, risk signals, verifiability, and external side effects.
2. Spec: goals/non-goals/GIVEN-WHEN-THEN AC/assumptions; pause only when a user-confirmation condition is met.
3. Design/Plan: interfaces, data flow, rollback, phases, and planned evidence per claim; add an execution graph when the parallelization condition is met.
4. Implement: when feasible, obtain a test/schema check/simulation/diff assertion that fails without the new behavior. When infeasible, record why and define alternative before/after evidence, then implement minimally. Red checks do not transition.
5. Verify: executable evidence, semantic scope/contract review, and adversarial challenge for high-risk surfaces.
6. Close: evidence for every AC, no new baseline failures, scope audit, and contract lifecycle processing.

## high-risk-bug

1. Reproduce: capture minimal reproduction and before evidence; state uncertainty when reproduction fails.
2. Root cause: build a falsifiable causal chain; abandon an assumption after two failed rounds.
3. Fix plan: minimal fix, blast radius, regression set, and rollback.
4. Implement: when feasible, observe the reproduction test fail; otherwise retain other before evidence and the reason, then minimally make it pass.
5. Verify/Attack: rerun before/after; review cause, scope, and high-risk surfaces.
6. Close: same as high-risk-feature.

## Contract Lifecycle and Artifacts

`candidate → active → hardened → deprecated`

- candidate: an event-triggered observation/inference; informative only, with provenance, scope, and date.
- active: repeated observation, user ruling, or incident evidence; requires an executable check/test.
- hardened: enforced by lint/CI/hook/test/schema; records location.
- deprecated: obsolete/replaced; retains reason and replacement ID.

Every 10 real tasks or one normal delivery cycle, batch-prune stale contracts and review hardening debt and promotion triggers.

- standard: use `docs/plans/<slug>/` only for multi-session work, handoff/audit, or residual risk that must persist.
- high-risk: create `spec.md`, `plan.md`, `evidence.md`, `review.md`, and `contract-candidates.md` only as applicable; do not create empty N/A artifacts.
```

---

## `docs/contracts/README.md`

```markdown
# Project Contract Index

| ID | Contract file/title | Status | Scope | Enforcement location |
|---|---|---|---|---|
{{discovered rules; explicit rules may be active, inferences only candidate}}

Lifecycle: `candidate → active → hardened → deprecated`. Only active/hardened contracts block work; candidates remain hypotheses.

## Entry Shape

- ID/status/short rule
- Rule and scope
- Why (incident, user ruling, or repeated evidence) plus date
- Provenance (file, task, or ruling)
- Check/test
- Enforcement level and location
- Last review date
- Deprecated reason/replacement ID when applicable

## Promotion and Pruning

- One observation only creates a candidate.
- Repeated observation, explicit user ruling, or incident evidence promotes to active.
- Only real lint/CI/hook/test/schema enforcement promotes to hardened.
- Mark stale rules deprecated; never silently erase history.
- User correction, recurrence, incident, an undocumented repeatable constraint, or evidence overturning an existing contract triggers a candidate.
- Every 10 real tasks or one normal delivery cycle, revisit candidates, hardening debt, and stale rules. One non-author read-back reviews promotion; if unavailable, ask the user.
```

## Project Instruction Wiring

```markdown
# Project Harness

Load the thin `harness` for development work; its risk router selects quick/standard/high-risk and then loads profile details on demand. The sole persistence path is `docs/plans/<slug>/`; contracts live at `docs/contracts/README.md`; quick reports evidence in the final response by default. Other process skills are profiles/state strategies, not parallel workflows. Never push, deploy, delete, or perform irreversible actions without explicit user authorization.
```
