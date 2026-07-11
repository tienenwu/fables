---
name: harness-writing
description: Use when standing up a project-specific harness development process (staged gates + project-contract system) for a new or existing project, or when the user says "build a harness", "adopt a development-process framework", or "set up contracts for this project". Applies to repos in any language/stack.
---

> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/harness-writing/SKILL.md) · English mirror

# Harness Writing — Generate a project-specific contract-driven development process

## Overview

Harness = a self-rewriting finite state machine: states have outputs, transitions rely on independent dual review, contracts are persistent memory, distillation is the feedback edge. This skill's job is to **generate a harness specific to some project** — the invariant core comes straight from the template (`harness-core-template.md`); the project parameters are filled in by exploration and hands-on testing.

**Core principle: don't reinvent the invariant core, don't fabricate the project parameters.** The core mechanisms (dual review, restate-to-confirm, hands-on verification, distillation) were validated in real projects at real cost — preserve them verbatim when generating. Mechanical-check commands, conventions, and initial contracts, however, must come from actual observation and actual runs against the target project.

## When to Use

- A new project starts and you want process and contracts from day one
- An existing project wants to adopt AI development discipline (with or without a CLAUDE.md)
- Not for: just adding one rule to an existing contract (edit the contract file directly); the target project already has a harness (modify it, don't regenerate)

## Generation Flow

### 1. Explore (read-only, to kill fabrication)

- **Existing project**: directory structure, build/test/lint commands (**run each command once to verify it works**; record its runtime and existing failure count as the baseline), CI config, existing CLAUDE.md/README conventions, git-log style and pain points, available reviewer subagent types, **the list of skills available in the environment** (brainstorming/spec/plan/TDD/code-review/debugging/verify family — used to fill the template's "Skill Utilization Map" so the generated harness applies existing skills at each stage instead of a bare prompt)
- **New project**: ask the user for stack/test framework/quality requirements (all at once), then stand up the minimal toolchain first (linter + test runner able to run an empty test), so there is something for the mechanical checks to act on
- Explicitly record any item you can't find as "none" — "this project has no CI" is itself a fact the AI must know

### 2. Fill the template to generate SKILL.md and references/pipelines.md

Read `harness-core-template.md`, fill every `{{SLOT}}`, and **produce two files**: the core `SKILL.md` (loaded for every task) and `references/pipelines.md` (the per-stage Pipeline A/B specs, loaded only for full-pipeline tasks) — the layering keeps chore/medium tasks from swallowing full-pipeline detail, mirroring the domain playbooks' SKILL+references convention. Iron rules:
- **No mechanical-check command may be written in without having been run** (a command that won't run turns the whole gate into a sham)
- The invariant-core clauses (dual review, iron rules, three-tier routing, distillation format) **must not be trimmed** — only project-specific content may be appended; if you think some clause doesn't apply → list the reason in the generation report for the user to decide, don't silently remove it
- The core SKILL.md's Step Zero must keep the "full-pipeline tasks load references/pipelines.md" routing pointer, or full-pipeline tasks can't reach the pipeline detail

### 3. Bootstrap the initial contracts

- **Existing project**: distill **3–8** initial contracts from CLAUDE.md/README/git log/code conventions; each must be able to point to "which file/phenomenon it was induced from"; split by domain into separate files (e.g. one each for style/testing/domain) + a README index
- **New project**: only create the README index and maintenance rules (including entry format and pruning duty); let real-combat distillation grow the contracts — cramming in imagined rules on day one is an anti-pattern
- Every contract entry uses the four-part format from the template (rule / why + date / executable check method / hardening status)

### 4. Wire it up (not wired = never used)

- Write the generated harness SKILL.md's `description` as an **auto-trigger** clause ("must load whenever a new feature / bug fix / behavior change is involved" + an escape hatch "quick fix / skip the process")
- Add a mandatory section to the project CLAUDE.md (pointing at the contract index + harness + the end-of-task distillation duty)
- Verify: confirm the skill shows up in the available list (open a new conversation, or check that the .claude/skills/ path is correct)

### 5. Verify delivery

- Dispatch 2 independent reviewers to review the generated artifacts (A: process completeness and operability; B: correctness of project parameters — do the commands run? are the contracts grounded?) — eat your own dog food
- **Smoke-run the whole thing once** with a small chore-tier task (a real task or a drill either works) to confirm the template fields fit and the gates have no snags
- Delivery report: list of generated files, exploration findings, basis for initial contracts, user to-dos (if any)

## Common Mistakes

| Mistake | Consequence / fix |
|---|---|
| Copying the source project's commands and paths directly | Mechanical checks won't run, the gate spins idle. Commands must be run and verified in the target project |
| Cramming the contracts full of generic best practices on day one | The AI fights existing conventions with idealized values. Contracts only take rules "induced from the current state" and "distilled from real combat" |
| Cutting dual review / restate-to-confirm "because the project is small" | These mechanisms are valuable exactly when you think you don't need them. Handle scale via three-tier routing, not by cutting mechanisms |
| Building the files but not wiring the CLAUDE.md/description triggers | The harness sits there and nobody loads it. Wiring is a delivery condition |
| Skipping the smoke test | A process doc never walked through will always have snags (fields don't fit, commands written wrong) |
| Declaring done after one round of review | The verdict must be filed; REJECT is a self-loop; the generated artifact itself must also pass dual review |

## Red Flags — stop the moment these thoughts appear

- "This project is simple, skip dual review" → solve the weight problem by splitting files, not by cutting redundancy
- "The command obviously looks right, no need to run it" → not actually run = fabricated
- "Let me write the contracts out more completely first" → over-specialized contracts are noise; let distillation grow them
- "This template clause doesn't seem to apply, remove it" → list it for the user to decide, don't silently delete

## Template

Full text of the invariant core: `harness-core-template.md` (same directory). When generating, read the whole file in, fill the slots, and adjust per the step-2 rules.
