> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/harness-writing/harness-core-template.md) · English mirror

# Harness v2 Invariant Core Template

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

Harness decides task risk, required states, transition evidence, stop/escalation conditions, and contract maintenance. Profiles choose states; adapters describe capabilities; domain playbooks decide how to work inside a state.

A state machine proves only that transitions were legal, not that conclusions are true. Every PASS connects claims to rerunnable evidence; "I reviewed it" is not evidence.

## Invariants

1. **Contracts first**: read `docs/contracts/README.md`; enforce only matching `active`/`hardened` contracts. Candidates may inform but never block.
2. **Route risk first**: record risk signals and profile before producing artifacts; file count is not the primary criterion.
3. **Mechanical checks before AI review**: {{safe, actually-run lint/test/build commands}}; red results do not enter review.
4. **Claim→Evidence**: attach a command, output, diff, or read-back to every AC/safety claim; no evidence means no PASS.
5. **Verify critical results**: the orchestrator reruns or samples delegated results; never relay self-report as evidence.
6. **Regression and scope**: {{baseline and comparison method}}; prove no new failures and no out-of-scope diff.
7. **User attention budget**: ask synchronously only for costly ambiguity, irreversible choices, external side effects, factual contradictions, or missing business knowledge.
8. **One process truth**: keep spec, plan, evidence, and review under `docs/plans/<slug>/`; other process docs must not create a parallel state machine.
9. **Review convergence**: only blocking findings trigger re-review; the fix-up round continues with the prior reviewer scoped to affected claims; a PASSed claim with unchanged evidence cannot be reopened; the review loop caps at two rounds, then escalates to the user.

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

| Signal | Score |
|---|---:|
| Hard to roll back or irreversible | +2 |
| Public API, schema, shared integration point, or cross-layer flow | +2 |
| Multiple reasonable interpretations with expensive rework | +1 |
| External side effect (production data, outbound message, release) | +2 |
| No reliable automated verification; release/device-only observation | +1 |

Always high-risk: auth/authorization, payments, destructive production-data changes, migrations, public schema, release/deploy, deletion/irreversible operations, and {{project-specific paths}}.

| Profile | Route | Required states |
|---|---|---|
| quick | 0–1 and no absolute trigger | contract scan → implement → mechanical verify → evidence summary |
| standard | 2–3 | investigate → short plan → implement → executable verify → semantic diff review → close |
| high-risk | 4+ or absolute trigger | load `references/pipelines.md`; spec/design/implement/verify/adversarial gate/close |

Borderline tasks route upward, but may downgrade with a recorded reason when ceremony costs clearly exceed reduced risk. Absolute triggers cannot be downgraded.

## When to Ask the User

Ask for product behavior/scope tradeoffs, costly ambiguity, public contracts/data formats, irreversible actions, outbound communication/push/deploy, and repository evidence that contradicts the user's statement.

Do not ask about naming, same-layer implementation order, or low-cost reversible internals. Decide and record the assumption to avoid confirmation fatigue.

## Evidence Ledger and Verdict

Write every transition to `docs/plans/<slug>/evidence.md`:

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

Reject when a required claim lacks evidence, evidence is not rerunnable without explanation, or residual risk exceeds the profile. After a fix, rerun affected claims plus regression; when the affected scope is unclear, default to the regression set rather than re-verifying every claim. If one assumption fails twice, return to the prior decision point instead of paraphrasing the same attempt.

Finding severity: **blocking** = names the specific AC, active/hardened contract, safety property, or regression it violates — only these trigger REJECT and a fix round; **advisory** = style, speculative edge cases, better-way suggestions — recorded in `review.md` alongside the PASS, may distill into contract candidates, never triggers re-review. Criterion: a finding that cannot name the specific clause it violates is advisory.

The review loop caps at two rounds (initial review plus one re-review); blocking findings remaining after round two → stop looping and escalate to the user with the full verdict ledger (high-risk may first let the adversarial reviewer adjudicate the single disputed point). A PASSed claim with unchanged evidence cannot be reopened; reopening requires new evidence or a related change.

## Reviewer Capabilities

- **Semantic**: requirements, spec, contracts, architecture, and scope; never replaces execution evidence.
- **Executable**: reproduction, build, tests, baseline, and AC; ignores author self-report.
- **Adversarial**: attempts to break auth/data/release/irreversible conclusions; mandatory only for high risk.

Reviewers count as independent only with different failure models and evidence paths. PASS may include suggestions; do not manufacture findings. Without a fresh reviewer, use orchestrator execution plus fresh read-back and record "limited independence."

Convergence rules: a fresh reviewer is used only for the first round (independence pays off on the first look) and the final gate before a high-risk close; after a fix, the re-review returns to the same reviewer's continued session with only the delta (fix diff plus new evidence for affected claims). Any fresh reviewer starts with the prior rounds' verdict ledger. Reviewer input is a fixed bundle (diff, AC, evidence.md, matched contracts), not free repo exploration.

## Contract Lifecycle

`candidate → active → hardened → deprecated`

- candidate: one observation/inference; informative only. Requires provenance, scope, and date.
- active: repeated observation, explicit user ruling, or incident evidence; requires an executable check/test.
- hardened: enforced by lint/CI/hook/test/schema; records location.
- deprecated: obsolete/replaced; retains reason and replacement ID.

At close: distill candidates, prune stale contracts, and revisit hardening debt. Never promote because "it looked true once"; explicitly report when there are no candidates.

## Artifacts

`docs/plans/<slug>/`: `spec.md` when needed, `plan.md`, `evidence.md`, `review.md`, and `contract-candidates.md`. Quick may keep only `evidence.md`, but never create another canonical path.
```

---

## `.claude/skills/harness/references/pipelines.md`

```markdown
# High-Risk Profiles

Core invariants, adapters, risk routing, evidence ledger, and contract lifecycle apply throughout.

## high-risk-feature (`feature-flow` supplies state techniques and artifact templates)

1. Discovery: existing patterns, matching contracts, risk signals, verifiability, and external side effects.
2. Spec: goals/non-goals/GIVEN-WHEN-THEN AC/assumptions; pause only when a user-confirmation condition is met.
3. Design/Plan: interfaces, data flow, rollback, phases, and planned evidence per claim.
4. Implement: create a verification that fails before each phase's minimal implementation; red checks do not transition.
5. Verify: executable evidence, semantic scope/contract review, and adversarial challenge for high-risk surfaces.
6. Close: evidence for every AC, no new baseline failures, scope audit, and contract lifecycle processing.

## high-risk-bug

1. Reproduce: capture minimal reproduction and before evidence; state uncertainty when reproduction fails.
2. Root cause: build a falsifiable causal chain; abandon an assumption after two failed rounds.
3. Fix plan: minimal fix, blast radius, regression set, and rollback.
4. Implement: observe the reproduction test fail, then minimally make it pass.
5. Verify/Attack: rerun before/after; review cause, scope, and high-risk surfaces.
6. Close: same as high-risk-feature.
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
- Revisit candidates, hardening debt, and stale rules at close. One non-author read-back reviews promotion; if unavailable, ask the user.
```

## Project Instruction Wiring

```markdown
# Project Harness

Load `harness` for development work; its risk router selects quick/standard/high-risk. The sole artifact path is `docs/plans/<slug>/`; contracts live at `docs/contracts/README.md`. Other process skills are profiles/state strategies, not parallel workflows. Never push, deploy, delete, or perform irreversible actions without explicit user authorization.
```
