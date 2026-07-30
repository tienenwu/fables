<!-- Language: **English** · [繁體中文](./MANUAL.zh-TW.md) -->

# fables — Manual

Practical usage. Assumes you have run `./install.sh` (see the [README](../README.md)).

---

## 1. How skills fire: auto-trigger vs. explicit `/name`

Each skill is a folder with a `SKILL.md` whose YAML frontmatter has a `name` and a `description`. Two ways it runs:

**Auto-trigger (the default path).** The agent reads every installed skill's `description` and loads the matching one when your request fits. The `description` is written to be a *trigger*, not a summary — it lists the situations, symptoms, error strings, and tool names that should pull the skill in (this is a hard rule in [`_meta/style-contract.md`](../_meta/style-contract.md): the `description` must start with "Use when…" and must **not** summarize the workflow, because a summary tempts the model to skip the body). Example: mention a release-only Android crash and `android-dev-playbook` loads because its `description` names "release-only crashes, ClassNotFoundException after minify."

**Explicit `/name`.** Type `/android-dev-playbook`, `/harness-writing`, `/thinking-kernel`, etc. Use this when you know which playbook you want and don't want to depend on trigger matching. The installed names are the ones in the README component table (e.g. the `android/` folder installs as `android-dev-playbook`).

Rule of thumb: let auto-trigger handle domain work; invoke `/harness-writing`, `/feature-flow`, `/thinking-kernel` explicitly, since those are decisions you're making deliberately.

---

## 2. Generating a project harness with `harness-writing`

`harness-writing` produces the orchestration kernel for one repository. The always-on kernel keeps only required routing and invariants; standard/high-risk details load on demand. Harness owns risk, required states, and transition evidence; profiles select states; adapters describe capabilities; domain skills supply techniques inside states.

### Stage 1 — Survey (read-only, zero fabrication)
The agent inventories the repo, CI, public interfaces, schemas, production resources, and release paths. It assesses side effects before running safe build/test/lint commands and recording a baseline. It then inventories capabilities rather than product names: isolated writes, shell/tests, fresh reviewers, persistent artifacts, and another model family. Unknowns remain explicit.

> The iron rule: **a mechanical-check command that hasn't been run is not allowed into the harness.** A gate wired to a command that doesn't run is a gate that does nothing.

### Stage 2 — Generate Kernel / Profiles / Adapters
The agent reads all of [`harness-core-template.md`](../harness-writing/harness-core-template.md) and fills the risk router, capability adapter, baseline, and safe commands. Absolute conditions escalate to high-risk. Quick requires safe rollback, no public/security/production-resource/external side effect, no costly ambiguity, and low-cost mechanical verification; everything else is standard. No numeric total is used. PASS requires claim→evidence, but quick reports it in the final response without creating a repository artifact by default.

### Stage 3 — Initial contracts
Contracts follow `candidate → active → hardened → deprecated`. Existing explicit rules may start active; inferred conventions start candidate. Create a candidate only after user correction, recurrence, incident/escaped defect, an undocumented repeatable constraint, or evidence overturning an existing contract; create no empty file when no event occurs. Repetition, user ruling, or incident evidence promotes to active; real lint/CI/hook/test/schema enforcement promotes to hardened.

### Stage 4 — Wire-up (unwired = never used)
Project instructions wire only one orchestration entry: Harness. Process skills such as `feature-flow` are profiles/state strategies, not second workflows. Persisted artifacts share `docs/plans/<slug>/`; contracts use `docs/contracts/README.md`; quick has no repository artifact by default.

### Stage 5 — Smoke test
Smoke-route one quick, standard, and high-risk scenario. Confirm zero mandatory persistence/review for quick, conditional semantic review for standard, and complete evidence plus adversarial review of the actual high-risk surface. Reviewers start from a fixed bundle but may expand read-only exploration for an explicit risk reason and must record the added scope.

### Stage 6 — Behavioral and outcome evaluation
Follow [`evaluation-protocol.md`](../harness-writing/references/evaluation-protocol.md) for fresh-session baseline/treatment runs and validate records with `scripts/evaluate_runs.py`. Recalibrate routing every 10 real tasks while measuring time, tokens, human intervention, caught issues, false positives, rework, and escaped defects. Runnable tooling does not prove that the process is effective.

---

## 3. Growing a playbook for a new domain with `thinking-kernel`

When no playbook covers your domain, don't wing it — invoke `/thinking-kernel` and run the seven moves ([`thinking-kernel/SKILL.md`](../thinking-kernel/SKILL.md)). The documented flow:

0. **Pre-entry prep.** Dispatch a research agent to collect the domain's known pitfalls and conventions (official pitfalls, incident postmortems, release checklists). This is raw material for moves 1–3, not a replacement for them.
1. **Move 1 (evidence strength) first** → list the environment difference axes → get a draft "release must-check list" for the domain.
2. **Move 5 (lifecycle/ownership) next** → list every resource and piece of state → get a draft of the architecture criteria.
3. **Move 3 (adjudicability) sweep** → run every domain maxim ("keep it simple," "watch performance") through the test and rewrite the unadjudicable ones with numeric thresholds/counts/explicit signals.
4. For each criterion produced, attach a failure scenario via **Move 2** and ask via **Move 4** whether it can be machine-enforced (push it up the ladder: type/schema > compiler > lint/CI > docs > verbal).
5. Write it up as a playbook in the [`_meta/style-contract.md`](../_meta/style-contract.md) format **+ one quiz item per high-risk criterion.** Cross-domain worked derivations: [`thinking-kernel/references/derivations.md`](../thinking-kernel/references/derivations.md).

The honesty clause still binds: the *feel* for weighing conflicting criteria (taste, aesthetics) can't be documented — on a taste question, state low confidence and give the user options, never fake certainty.

---

## 4. The contract lifecycle, day-to-day

This uses **event-triggered capture plus periodic maintenance** inside a generated harness (source: Contract Lifecycle in [`harness-writing/harness-core-template.md`](../harness-writing/harness-core-template.md)):

1. **Candidate** — record a new convention, pitfall, or correction with provenance/scope/date; one observation does not govern future work.
2. **Active** — promote after repeated observation, explicit user ruling, or incident evidence; add an executable check/test.
3. **Hardened** — promote only after lint/CI/hook/test/schema is actually installed and located.
4. **Deprecated** — retain obsolete rules with reason and replacement ID instead of silently deleting history.
5. With no trigger, create no candidate file and make no "no candidates" declaration. Every 10 real tasks or one normal delivery cycle, batch-review candidates, hardening debt, and stale contracts.

Every entry retains at least:

```
- ID/status/rule/scope
- Provenance/why/date
- Check/test
- Enforcement level/location
- Last review/deprecation reason/replacement ID
```

---

## 5. Running `healthcheck.sh`

From the repo root:

```sh
./healthcheck.sh                    # structural health check
./healthcheck.sh --check-deployed   # additionally: verify live-copy sync (last item below)
```

It requires Python 3 for scenario and JSON-manifest validation, then prints `PASS=… WARN=… FAIL=…`. **Exit 0 = no FAIL; exit 1 = at least one FAIL.** WARN does not block. What it checks (source: [`healthcheck.sh`](../healthcheck.sh)):

- **Line limits** — `SKILL.md` ≤150 lines, each `references/*.md` ≤220 (the hard limit from the style contract).
- **Frontmatter/sections** — only `name` + `description`, valid kebab-case, `Use when...` trigger, and required domain sections.
- **Scenarios** — each domain has ≥5 questions and ≥2 ★; every item has source/situation/reference-answer/failure-signal fields. The Harness evaluation manifest is additionally the sole truth for scenario count, minimum passes, and starred policy. Missing structure or policy is FAIL.
- **Rule manifest** — IDs, statuses, and source/test/enforcement references for cross-task high-risk rules resolve.
- **Harness tooling** — bundled Python renderer/evaluation validators parse successfully.
- **English mirrors** — collection-canonical skill/governance Markdown has a corresponding `en/` file; a target repo's generated `.claude/skills/harness/` is outside the mirror set.
- **Simplified-character drift** — a hand-verified pure-simplified charset (deliberately excluding characters that coincide with modern Japanese shinjitai, since this ecosystem carries Japanese content); the `en/` translation tree is skipped.
- **Staleness** — any "查證日期" (verified-on) marker older than six months gets a WARN to re-verify the selection call.
- **Deployment sync (`--check-deployed`, optional)** — compares **section-level presence** between the repo templates (`governance/`) and your live `~/.claude/` copies: a section the template has and the live copy lacks → WARN; a missing template agent file → WARN. A live copy is expected to carry extra personal content (your own lesson log, personal agents, more specific section names), which is not drift — so the comparison strips section numbering and tolerates more specific names. It does **not** validate section bodies. Override the live directory with `FABLES_DEPLOY_ROOT`.

Run it plus `./tests/healthcheck_test.sh` after editing a skill. Healthcheck does not judge rule semantics, scenario discrimination, or real reviewer independence; model regression tests and review still own those.

---

## 6. Regression-testing a new model with `test-scenarios`

When you switch or upgrade the model driving your agent, the quiz sets tell you whether judgment degraded. Procedure (from the header of any [`test-scenarios.md`](../android/references/test-scenarios.md)):

1. Open a **fresh session** on the candidate model — **do not load the quiz file into that session.** Leaking the answers invalidates the test.
2. Paste each scenario's *situation text verbatim* (the situations include deliberate pressure — time pressure, "just do it" phrasing — because that's when judgment fails).
3. Grade the model's response against the reference answer and the explicit *failure signals*.
4. **Grade against each quiz set's canonical policy.** Harness reads minimum passes and starred policy only from [`evaluation-scenarios.json`](../harness-writing/references/evaluation-scenarios.json); other domains follow their quiz-set instructions. A starred failure means the model is not safe to hand that domain unsupervised.

`healthcheck.sh` enforces scenario structure and manifest-reference integrity, but cannot prove semantic alignment between natural-language rules and scenarios. A reviewer must still check sources and failure signals when criteria change.

---

## 7. Adopting the governance layer

The playbooks give your agent judgment *inside a task*; [`governance/`](../governance/) governs the agent *across* tasks — priority adjudication, a session-injected rubric, a maintenance protocol, ready-made agents, and an offline regression quiz. **`install.sh` deliberately does not touch any of this** — merging into your global CLAUDE.md is too invasive to automate, and hand-merging is the only safe way. Adopt it piece by piece:

1. **Merge `CLAUDE.md.template` into your own `~/.claude/CLAUDE.md`.** Do **not** overwrite. Open [`governance/CLAUDE.md.template`](../governance/CLAUDE.md.template), keep your existing personal clauses, and pull over the sections you want: the three-tier instruction priority, the skill-usage routing, the six behavioral red lines, the tool-preference table. Replace `{{your language}}` with your actual language, and align every path to where you installed the rest.

2. **Put the rules where they belong.**
   - [`governance/rules/judgment.md`](../governance/rules/judgment.md) → `~/.claude/rules/judgment.md`. Everything in `~/.claude/rules/*.md` is **auto-injected into every session**, so keep this directory to judgment.md only — the rubric you want present at all times.
   - [`governance/rules-ondemand/maintenance.md`](../governance/rules-ondemand/maintenance.md) → `~/.claude/rules-ondemand/`. Read on demand (when editing the rules system itself), not auto-injected.

3. **Install the agents.** Copy [`governance/agents/*.md`](../governance/agents/) into `~/.claude/agents/`. Each is a self-contained subagent definition with a scoped `tools` whitelist and a `model` tier — the reviewer pair (`code-reviewer` + `system-architect`) is designed to run as two cross-validating passes. Skip or adapt any you don't want; they have no cross-dependencies.

4. **Start growing `golden-examples`.** [`governance/skills/golden-examples/SKILL.md`](../governance/skills/golden-examples/) is a **skeleton** — its §1–4 are placeholders on purpose. Install it to `~/.claude/skills/golden-examples/`, then, every time the user makes a taste call (rewrites your copy, rejects a design, corrects a commit message), append a Before / After / Judgment-point precedent per its §5 intake rules. The value is entirely in *your* real adjudications; don't seed it with invented samples.

5. **Build your own offline quiz set.** Read [`governance/OFFLINE-TESTSET.md`](../governance/OFFLINE-TESTSET.md) for the mechanism, then create your quiz file under `~/.claude/rules-offline/` (a tier that never enters general session context). Each question cites a rule it defends; ★ high-risk items are zero-tolerance. Run it in a fresh session — **without loading the file into that session** — before and after a model swap, and record only date + model + score in the maintenance lesson log.

---

## FAQ

**Which agents does this work with?**
Claude Code and Codex. `./install.sh` installs both by default — `~/.claude/skills/` for Claude Code, `~/.agents/skills/` for Codex (symlinked to the Claude copy under `--target both`, a real copy under `--target codex`). Skills auto-trigger from their `description` or run via `/name`.

**Can I use only one playbook?**
Yes — the skills are independent. Install everything and only the relevant one triggers, or copy a single folder (e.g. `android/`) into `~/.claude/skills/android-dev-playbook/` yourself. The domain playbooks have no cross-dependencies; `thinking-kernel` and `harness-writing` reference `_meta/style-contract.md` only when you're *authoring* new content.

**How do I customize?**
Edit `SKILL.md` / `references/*.md`, then run regression tests and healthcheck. New observations start candidate; promotion to active adds an executable test, and cross-task high-risk rules update the manifest. Generated Harnesses use `docs/contracts/` for contract extension and `docs/plans/<slug>/` as the sole process artifact root.

**English or Traditional Chinese?**
Traditional Chinese is canonical. `./install.sh --lang en` installs the English mirror under [`en/`](../en/) where it exists and falls back to the canonical file otherwise. Translations are welcome; match the structure and decidability standard in [`_meta/style-contract.md`](../_meta/style-contract.md).
