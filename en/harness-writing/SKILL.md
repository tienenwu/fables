---
name: harness-writing
description: Use when creating, regenerating, or auditing a repository-specific development harness, contract system, risk router, evidence gate, or project workflow policy.
---

> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/harness-writing/SKILL.md) · English mirror

# Harness Writing — Generate a Repository-Specific Evidence-Driven Workflow

## Core Model

The Harness is the sole orchestration kernel: the always-on kernel keeps only routing and invariants while standard/high-risk details load on demand; risk conditions and claim→evidence gates control state transitions, and evidence does not mean creating a repository artifact every time. Profiles select required states; adapters describe available capabilities; contracts retain project judgments; domain playbooks provide techniques inside a state.

Do not reinvent invariants or invent project parameters. File count is only a supporting signal; route primarily by reversibility, blast radius, ambiguity, external side effects, and verifiability.

## When to Use

- A new project needs a Harness, contract index, and mechanical-check baseline.
- An existing project needs AI workflow adoption or recalibration.
- An existing Harness needs an audit for dual sources of truth, fake evidence, review ceremony, or contract pollution.
- Not for adding one already-decided project contract; edit it through the existing lifecycle.

## Generation Workflow

### 1. Discover (read-only)

- Inventory structure, CI, existing rules, integration points, public interfaces, production resources, and release paths.
- Assess side effects before build/test/lint; run each safe command once and record duration, output, and baseline failures. Do not run commands that may write production resources; record the limitation.
- Inventory capabilities rather than product names: isolated writes, shell execution, tests, fresh reviewers, persistent artifacts, and access to another model family.
- Derive every quick eligibility condition and absolute high-risk trigger from real project evidence. Do not manufacture precision with numeric totals; record absent items as "none."
- If a Harness exists, modify it instead of generating a second one.

### 2. Generate Kernel / Profiles / Adapters

Read all of `harness-core-template.md` and fill every `{{SLOT}}`. Do not silently remove these invariants:

1. Contracts and instruction precedence come first.
2. Mechanical checks precede AI review.
3. PASS requires claim→evidence; reviewer self-report is not evidence.
4. Spend user attention only on costly ambiguity, irreversible choices, or external side effects.
5. Preserve regression baselines and scope checks.
6. Use the `candidate → active → hardened → deprecated` contract lifecycle.
7. Degrade honestly when independent reviewers are unavailable; never pretend two reviews occurred.
8. Review convergence: only blocking findings trigger re-review; re-reviews continue the prior reviewer scoped to the delta; a PASSed claim with unchanged evidence cannot be reopened; the loop caps at two rounds, then escalates to the user.
9. Scale evidence persistence by profile: quick reports evidence in the response by default; standard persists for handoff/audit/multi-session/residual risk; high-risk persists the full ledger.
10. Prepare for parallel execution only when a plan has at least two work packages: name dependency, writable scope, validation, handoff, and integration owner; serialize work with unfrozen shared contracts or overlapping writes, and add no artifact burden to quick.

List any proposed exception and its reason for user adjudication.

Write the parameters as JSON, then run `scripts/render_harness.py --template harness-core-template.md --config <config.json> --output <target-repo>` to produce the three artifacts. The renderer proves only field completeness, full slot resolution, and overwrite refusal; discovery evidence must still prove every parameter.

### 3. Seed Contracts

- Existing explicit rules may start as `active`; include provenance and a test/check.
- Rules inferred from code conventions start as `candidate`, never active from one observation.
- New projects get only an index, schema, and maintenance rules—not imagined best practices.
- Create a contract candidate only after a user correction, recurrence, incident/escaped defect, an undocumented repeatable constraint, or evidence overturning an existing contract. Create no empty file when no event occurs.
- Promote a candidate after repeated observation, an explicit user ruling, or concrete incident evidence; promote to hardened only after low-cost mechanical enforcement exists.

### 4. Wire It In

- Generate `.claude/skills/harness/SKILL.md`, `references/pipelines.md`, and `docs/contracts/README.md`.
- Project instructions point to one orchestration entry: Harness. Process skills such as `feature-flow` become profiles/state strategies, not a second state machine.
- Store persisted artifacts under `docs/plans/<slug>/`; quick has no repository artifact by default. Legacy paths may remain as compatibility entries only when one canonical source is named.

### 5. Validate Delivery

- Smoke-route one quick, standard, and high-risk scenario; verify zero mandatory persistence for quick, conditional persistence for standard, and complete evidence for high-risk.
- Run `rg '\{\{[^}]+\}\}' .claude/skills/harness docs/contracts` against rendered output; any remaining slot blocks delivery.
- Confirm mechanical commands are safe and executable and adapters reference real capabilities.
- When independent review exists, add semantic review to standard only for costly ambiguity, shared contracts, broad diffs, or verification gaps; add adversarial review to the high-risk surface actually present. Otherwise use fresh read-back/real execution and disclose the limitation.
- Deliver the file list, discovery evidence, baseline, risk router, adapter capabilities, initial contract states, and unverified items.

## Red Lines

- ❌ File count as the only risk signal; a one-file migration can still be high-risk.
- ❌ Calling identical prompts and evidence paths an independent double review.
- ❌ PASS/REJECT verdicts without claim→evidence.
- ❌ Turning "evidence is required" into "every quick task must create evidence.md."
- ❌ Promoting a one-off observation directly to an active contract.
- ❌ Keeping Harness and another complete process source of truth in parallel.

## References Index

- `harness-core-template.md`: read in full before generation; never reconstruct from this summary.
- `references/evaluation-protocol.md`: read when changing models, calibrating routing, or measuring process cost/effectiveness.
- `references/evaluation-scenarios.json`: canonical scenario ID/star mapping for the behavioral gate.
- `references/test-scenarios.md`: run in a fresh session after model swaps or changes to risk routing, evidence, or contract lifecycle.
- `scripts/render_harness.py`: validate slots and safely create the three canonical artifacts.
- `scripts/evaluate_runs.py`: validate JSONL behavioral records, summarize effectiveness metrics, and enforce the gate.
