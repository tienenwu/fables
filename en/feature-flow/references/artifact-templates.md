> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/feature-flow/references/artifact-templates.md) · English mirror

# high-risk-feature Artifact Templates

Canonical location: `docs/plans/<slug>/`. Keep non-applicable headings with `N/A + reason`; never create a parallel `specs/changes/` workflow.

## `spec.md`

```markdown
# <Change Name> — Spec

## Why
- Problem/user story
- Why now; cost of not doing it

## Scope
- In
- Out/non-goals

## Acceptance Criteria
- AC-1 GIVEN <precondition> WHEN <action> THEN <observable result>
- AC-2 ...

## Assumptions and User Decisions
- Reversible assumption: <agent choice + reason>
- Decision requiring confirmation: <user ruling + date>

## Rollback Conditions
- Signal that requires disable/rollback
```

## `plan.md`

```markdown
# Plan

## Risk Assessment
| Signal | Score | Evidence |
|---|---:|---|
| Hard to roll back/irreversible | 0/2 | ... |
| Public contract/schema/integration | 0/2 | ... |
| Costly ambiguity | 0/1 | ... |
| External side effect | 0/2 | ... |
| No reliable automated verification | 0/1 | ... |

- Absolute trigger: yes/no + reason
- Profile: high-risk-feature
- Matching contracts: IDs

## Architecture and Existing Pattern
- Data/component flow
- Existing `file:line` followed

## Key Decisions
| Decision | Options | Choice | Reason/rollback |
|---|---|---|---|

## Interfaces and Migration
- Public API/schema/compatibility period/flag/data handling

## Phases
1. Phase: files/behavior/acceptance/planned evidence/rollback
2. ...

## Planned Evidence
| Claim | Type | Command/environment | Expected result |
|---|---|---|---|
| AC-1 | test | ... | ... |
| regression | baseline | ... | no new failures |
| scope | diff | ... | phase files only |

## Deviation Log
- Date/original decision/implementation evidence/new choice/affected claims
```

## `evidence.md`

```markdown
# Evidence Ledger

## Baseline
- Date/environment/command/exit code/existing failures

## Claims

~~~yaml
- claim: AC-1 <testable assertion>
  evidence:
    type: test | command | diff | read-back | manual
    source: <full command, file, CI run, or device>
    result: <exit code + key output/evidence link>
  verifier: <person/system>
  residual_risk: none | <explicit>
  verdict: PASS | REJECT
~~~

## Regression Comparison
- Baseline → final; new failures: 0/list

## Scope Audit
- Changed file → phase/AC; remove or return to Plan when unmapped
```

## `review.md`

```markdown
# Review

## Semantic Review
- Requirements/contracts/architecture/scope
- Evidence gaps, not preferences
- Verdict: PASS/REJECT

## Executable Verification
- Commands rerun and evidence-ledger comparison
- Verdict: PASS/REJECT

## Adversarial Review
- Surface: auth/data/release/irreversible
- Claim challenged, method, result
- Verdict: PASS/REJECT/N/A + reason

## Independence Disclosure
- Reviewer/model family/evidence path/limitations

## Residual Risks and Rollout
- Risk/monitoring/feature flag/rollback owner
```

## `contract-candidates.md`

```markdown
# Contract Candidates

## <Candidate Rule>
- status: candidate
- rule/scope
- provenance: task, file, or user ruling
- evidence: why it may recur
- proposed check/hardening
- promotion trigger: repeated observation/user ruling/incident evidence

When empty: `No new reusable judgment was observed in this task.`
```
