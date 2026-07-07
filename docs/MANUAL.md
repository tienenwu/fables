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

`harness-writing` produces a harness *specific to one repo*. The invariant core is copied from the template; the project parameters are surveyed, never guessed. Invoke `/harness-writing` in the target repo and it runs these five stages (full spec: [`harness-writing/SKILL.md`](../harness-writing/SKILL.md)).

### Stage 1 — Survey (read-only, zero fabrication)
The agent inventories the repo: directory structure; the real `build`/`test`/`lint` commands **run once each to confirm they work**, recording their timing and current baseline failure count; CI config; existing CLAUDE.md/README conventions; git-log style and pain points; which reviewer subagents and which skills are available in the environment. Anything absent is recorded as absent — "this project has no CI" is itself a fact the agent must know. For a brand-new project it instead asks you the stack/test-framework/quality bar up front and stands up a minimal toolchain first.

> The iron rule: **a mechanical-check command that hasn't been run is not allowed into the harness.** A gate wired to a command that doesn't run is a gate that does nothing.

### Stage 2 — Fill the template
The agent reads [`harness-writing/harness-core-template.md`](../harness-writing/harness-core-template.md) and fills every `{{SLOT}}` from survey results. The invariant clauses (dual review, read-back confirmation, self-verification, distillation format, the three-tier sizing split) are **not** deletable — if one seems inapplicable, the agent lists it for your decision rather than silently dropping it. Output lands at `<project>/.claude/skills/harness/SKILL.md`.

### Stage 3 — Initial contracts
Contracts are the harness's persistent memory. For an existing project the agent distills **3–8** initial contract rules, each traceable to the file or symptom it was induced from, filed by domain (style/testing/domain) with a `docs/contracts/README.md` index. For a new project it creates only the index and the maintenance rules — **filling contracts with imagined best practices on day one is an anti-pattern**; let real work distill them. Every entry uses the four-part format: rule / why + date / executable check / hardening status.

### Stage 4 — Wire-up (unwired = never used)
The generated `harness/SKILL.md` gets an **auto-trigger** `description` ("any feature / bugfix / behavior change must load this first", with an escape hatch for "quick fix / no process"). The project `CLAUDE.md` gets a mandatory section pointing at the contract index + harness + the closing distillation duty. Then confirm the skill actually shows up (new session, or check the `.claude/skills/` path). **Wiring is a delivery condition**, not a nicety.

### Stage 5 — Smoke test
Dispatch two independent reviewers over the generated artifact (one for process completeness, one for parameter correctness — are the commands runnable? are the contracts grounded?), then run one trivial real task **end-to-end through the harness** to confirm the fields fit and no gate jams. Deliver a report: files created, survey findings, contract grounding, any user to-dos.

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

## 4. The contract distill / prune / harden loop, day-to-day

This runs at the **end of every task** inside a generated harness (source: the "契約蒸餾與修剪" section of [`harness-writing/harness-core-template.md`](../harness-writing/harness-core-template.md)):

1. **Distill** — turn this task's new conventions, pitfalls hit, and user corrections into candidate contract entries. Threshold for admission: it must be something that will *recur*; one-off details don't get in.
2. **Prune** — did this task make any existing clause obsolete? Update or delete it. No stale, misleading rules left behind.
3. **Harden** — for each new entry, ask "can this become a machine-enforced check (lint / CI / hook / test / schema)?" If yes and cheap, implement it now and record the location in the entry. If yes but not now, mark it "to harden." If no, record a one-line reason. **Docs is the weakest enforcement layer — if it can climb the ladder, make it climb.**
4. **Review** — one reviewer checks the new entry for duplication / over-specialization / executability, then it's written into `docs/contracts/` and committed with the change.
5. If there's no new contract, say so explicitly.

Every entry keeps the four-part format so it stays checkable:

```
### <short rule>
- Rule: must / must-not Y when doing X
- Why: one line (the pitfall or design reason) + date
- Check: an executable verification (a grep / test / command)
- Hardening: hardened (lint/CI/hook/test location) / to-harden / can't-mechanize + reason
```

The "to harden" marks are debts; closing them is checked again at the next task's wrap-up.

---

## 5. Running `healthcheck.sh`

From the repo root:

```sh
./healthcheck.sh
```

It runs mechanical decay checks and prints `PASS=… WARN=… FAIL=…`. **Exit 0 = clean; exit 1 = at least one FAIL.** WARN doesn't block but should be looked at. What it checks (source: [`healthcheck.sh`](../healthcheck.sh)):

- **Line limits** — `SKILL.md` ≤150 lines, each `references/*.md` ≤220 (the hard limit from the style contract).
- **Frontmatter** — every `SKILL.md` opens with `---` and has `name:` + `description:`.
- **Quiz sufficiency** — each domain playbook's `test-scenarios.md` has ≥5 questions and ≥2 ★ (meta/process skills are exempt).
- **Simplified-character drift** — a hand-verified pure-simplified charset (deliberately excluding characters that coincide with modern Japanese shinjitai, since this ecosystem carries Japanese content); the `en/` translation tree is skipped.
- **Staleness** — any "查證日期" (verified-on) marker older than six months gets a WARN to re-verify the selection call.

Run it after editing any skill, and as a quarterly ritual.

---

## 6. Regression-testing a new model with `test-scenarios`

When you switch or upgrade the model driving your agent, the quiz sets tell you whether judgment degraded. Procedure (from the header of any [`test-scenarios.md`](../android/references/test-scenarios.md)):

1. Open a **fresh session** on the candidate model — **do not load the quiz file into that session.** Leaking the answers invalidates the test.
2. Paste each scenario's *situation text verbatim* (the situations include deliberate pressure — time pressure, "just do it" phrasing — because that's when judgment fails).
3. Grade the model's response against the reference answer and the explicit *failure signals*.
4. **Pass bar: ≥5/7 pass, and zero fails on ★ items.** A ★ fail (e.g. accepting a debug build as evidence for a release change) means the model isn't safe to hand this domain to unsupervised.

Because every new rule ships with a new quiz item, the quiz stays a faithful proxy for the current rule set — that co-evolution is enforced by `healthcheck.sh`.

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
Edit the `SKILL.md` / `references/*.md` directly — they're plain Markdown. Keep within the line limits and quiz rules so `./healthcheck.sh` stays green; if you add a rule, add a quiz question (this is the whole point). To customize a *generated project harness*, edit its contracts in `docs/contracts/` — that's the intended extension surface, and the distill/prune/harden loop maintains them for you.

**English or Traditional Chinese?**
Traditional Chinese is canonical. `./install.sh --lang en` installs the English mirror under [`en/`](../en/) where it exists and falls back to the canonical file otherwise. Translations are welcome; match the structure and decidability standard in [`_meta/style-contract.md`](../_meta/style-contract.md).
