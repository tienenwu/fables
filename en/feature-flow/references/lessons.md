> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/feature-flow/references/lessons.md) · English mirror

# high-risk-feature Field Lessons

## Many Files Do Not Mean High Risk

| Signal | Route |
|---|---|
| Mechanical multi-file sync with complete automation | quick/standard |
| One file changing migration, auth, release, or production data | high-risk |
| Public API/schema/shared integration/cross-layer flow | high-risk |
| No material design tradeoff and safe rollback | return to risk router and downgrade |

File count reflects only part of blast radius. Using it alone creates both missed risk and over-engineering.

## User Confirmation Is a Finite Resource

Spend confirmation on costly ambiguity, product behavior, scope, public contracts, irreversible actions, and external side effects. The agent decides low-cost reversible choices and records assumptions.

Asking for approval at every stage creates confirmation fatigue; users may then approve the truly dangerous choice by habit.

## Evidence Disproving Design Is Healthy Feedback

- Append a deviation record to `plan.md`; do not rewrite history.
- Name the evidence that disproved the decision and the affected claims.
- After one assumption fails twice, return to the prior decision point; a third exception is not progress.
- If the AC itself is impossible, return to Spec for user scope adjudication.

## Reviewer Independence Comes from Failure Models

Two reviewers using the same prompt, model, and evidence path have correlated errors. Useful separation is:

- semantic: requirements, contracts, architecture, and scope.
- executable: reproduction, tests, build, baseline, and AC.
- adversarial: attempts to break auth/data/release/irreversible claims only when high-risk.

Disclose when independence is unavailable; another self-review is not double review. Downgrade opinions without a failure scenario or evidence gap to suggestions. Start reviewers from a fixed evidence bundle, but allow read-only expansion for an explicit risk reason and record the added scope: bound verdicts, not evidence discovery.

## Claim→Evidence Beats Checklists

A checklist proves only that someone checked a box. The evidence ledger records full command/environment, exit code, key output, verifier, and residual risk so another person can rerun it.

Green CI supports only "these CI commands passed"; it does not automatically prove functional correctness or release safety.

## Contracts Start as Candidates

A single incident may be a one-off or a misdiagnosis. Create a candidate only after a user correction, recurrence, incident/escaped defect, an undocumented repeatable constraint, or evidence overturning an existing contract; create no empty file when no event occurs. Promote after repetition, explicit user ruling, or incident evidence. Promote to hardened only after real lint/CI/test/schema enforcement.

Every 10 real tasks or one normal delivery cycle, batch-review candidates, hardening debt, and stale contracts. Mark stale contracts deprecated with a replacement instead of silently deleting or continuing to mislead.

## One Source of Truth

With Harness, `feature-flow` is the high-risk-feature profile. Keep all artifacts under `docs/plans/<slug>/`; do not maintain `specs/changes/`, OpenSpec archive, and Harness verdict as parallel states.

When legacy paths must remain, store links to canonical artifacts rather than copies.

## Ship Boundary

Device/release verification may find 2–5 issues and return to Implement; that is a normal fix loop. Never push, merge, deploy, delete, or perform irreversible actions without explicit authorization, and never generalize one authorization into permanent permission.
