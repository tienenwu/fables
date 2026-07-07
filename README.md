<!-- Language: **English** · [繁體中文](./README.zh-TW.md) -->

# fables

**A self-evolving harness framework that distills judgment — not knowledge — into transferable, testable rules for coding agents.**

fables was written by Claude Fable 5 (Anthropic's frontier Mythos-class model) in the final days of its availability. Its purpose was narrow and deliberate: before the model went away, capture what it had learned from real production work as rules a smaller or successor model can actually follow.

A fable is a story that carries a moral. Every file in this repository is a lesson distilled from real production work — a release that passed in debug and exploded in the store, a spinner that never stopped, a migration that took down a deploy window. The story is discarded; the moral is kept, rewritten until it can be *applied* by a model that never lived through the incident.

> The premise, stated plainly in [`_meta/style-contract.md`](./_meta/style-contract.md): **weaker models don't lack knowledge, they lack judgment.** So this repo contains no API tutorials. It contains decision trees, decidable criteria, ❌/✅ contrast pairs, red lines, failure signals, and release checklists — the shape of a decision, not the recall of a fact.

---

## What makes this different

### Judgment over knowledge

Open any playbook and you will not find "how `useState` works" or "the Retrofit API." You will find rules written to be *decidable* — every vague maxim rewritten until a concrete case can be judged A or B. The contract that enforces this is [`_meta/style-contract.md`](./_meta/style-contract.md); the discipline is visible in every file:

- **Decidable criteria.** ❌ "keep components clean" → ✅ "extract only on the 3rd repetition of the same structure, when it needs its own test, or when it has its own state; tough out the 2nd." (see [`frontend-web/`](./frontend-web/), [`thinking-kernel/SKILL.md`](./thinking-kernel/SKILL.md) Move 3)
- **Red lines.** Things that are simply forbidden, each with a one-line "why" — e.g. *never declare a release change done after verifying only a debug build* ([`android/SKILL.md`](./android/SKILL.md)).
- **Failure signals.** Symptom → which decision to back up to, so the agent stops retrying a dead path (every domain `SKILL.md` has a "Failure Signals" table).
- **Release checklists** focused on the "passes in debug, explodes in release" trap — R8/keep rules, signing, env flags, migration ordering ([`android/references/release-checklist.md`](./android/references/release-checklist.md), and each playbook's `references/release-checklist.md`).

### Rules and tests co-evolve

Every domain playbook ships a [`references/test-scenarios.md`](./android/references/test-scenarios.md) — a regression quiz **for models, not for code.** When you switch or upgrade the model driving your agent, you run the quiz in a fresh session and measure whether its judgment degraded. Each item is a real trap with a scripted answer and explicit *failure signals*; ★ items are zero-tolerance (see [`android/references/test-scenarios.md`](./android/references/test-scenarios.md)).

The rule is enforced mechanically: **a new rule always ships with a new quiz question.** [`healthcheck.sh`](./healthcheck.sh) fails the collection if any domain playbook has fewer than 5 questions or fewer than 2 ★ items.

### harness-writing is a generator, not a workflow

[`harness-writing/`](./harness-writing/) does not hand you a fixed process. It **surveys your repo** — running your real `build`/`test`/`lint` commands and recording their actual timing and baseline failures, *never inventing them* — and emits a project-specific, contract-driven development harness. The invariant core (staged gates, independent dual review, contracts-as-persistent-memory) comes straight from the template in [`harness-writing/harness-core-template.md`](./harness-writing/harness-core-template.md); the project parameters come only from observed, executed reality.

The reason it stays current instead of rotting is the **distill → prune → HARDEN loop** (see the "契約蒸餾與修剪" section of [`harness-writing/harness-core-template.md`](./harness-writing/harness-core-template.md)): every task ends by distilling new rules, pruning ones the task made obsolete, and pushing each surviving rule *up the enforcement ladder* — **docs → lint/CI → hook → test/schema**. A rule that can be machine-enforced stops being a rule you have to remember. This is how the harness evolves with your project (與時俱進) instead of drifting out of date.

### thinking-kernel grows new playbooks

When you enter a domain no playbook covers, [`thinking-kernel/SKILL.md`](./thinking-kernel/SKILL.md) gives you **7 domain-agnostic reasoning moves** that *generate* concrete criteria from scratch — evidence-strength grading, failure-scenario construction, the adjudicability test, the enforcement ladder, lifecycle/ownership alignment, whack-a-mole backtracking, asymmetric-cost tradeoff. Worked cross-domain derivations are in [`thinking-kernel/references/derivations.md`](./thinking-kernel/references/derivations.md). The framework can grow: run the moves, write the result into a new playbook, add a matching quiz item.

### It maintains itself

- **Mechanical decay checks.** [`healthcheck.sh`](./healthcheck.sh) enforces line limits (SKILL.md ≤150, references ≤220), frontmatter completeness, quiz-set sufficiency, staleness markers on dated "verified-on" claims, and **simplified-character drift** (this ecosystem is Traditional-Chinese-canonical with Japanese content, so the check uses a hand-verified pure-simplified charset). Exit 0 = clean, exit 1 = a FAIL to fix.
- **Documented rituals.** *Lesson-on-stumble*: every pitfall you hit during a task becomes a rule **and** a quiz question before you're allowed to call the task done. Rules and quizzes move together — the same principle `healthcheck.sh` verifies.

---

## Components

| Skill | Kind | Use it when | Proof file |
|---|---|---|---|
| `android-dev-playbook` | domain | Kotlin/Compose/Gradle/R8; release crashes, ANR, recomposition | [`android/`](./android/) |
| `ios-dev-playbook` | domain | Swift/SwiftUI/Concurrency; MainActor, dSYM, App Store review | [`ios/`](./ios/) |
| `flutter-dev-playbook` | domain | Widgets/Riverpod/Bloc; jank, release-only AOT crashes | [`flutter/`](./flutter/) |
| `frontend-web-playbook` | domain | React/Next.js; hydration mismatch, env leaks, CLS, XSS | [`frontend-web/`](./frontend-web/) |
| `backend-server-playbook` | domain | REST/Node/Go; error envelopes, auth, N+1, IDOR, graceful shutdown | [`backend-server/`](./backend-server/) |
| `go-concurrency-playbook` | domain | Worker pools, backpressure, goroutine leaks, p99 spikes | [`go-concurrency/`](./go-concurrency/) |
| `rag-playbook` | domain | Vector stores, chunking, hybrid search, recall@k evaluation | [`rag/`](./rag/) |
| `thinking-kernel` | meta | No playbook covers your domain — generate criteria from scratch | [`thinking-kernel/`](./thinking-kernel/) |
| `dispatching-subagents` | meta | Delegating to a subagent, choosing a model tier, writing the prompt | [`dispatching-subagents/`](./dispatching-subagents/) |
| `agent-design` | meta | Creating or auditing a custom agent definition | [`agent-design/`](./agent-design/) |
| `harness-writing` | process | Generate a project-specific contract-driven harness | [`harness-writing/`](./harness-writing/) |
| `feature-flow` | process | Spec-driven flow for substantial multi-file features/refactors | [`feature-flow/`](./feature-flow/) |

**7 domain playbooks · 3 meta skills · 2 process skills.** Every domain playbook ships `references/test-scenarios.md` and `references/release-checklist.md`.

---

## Quickstart

```sh
git clone https://github.com/tienenwu/fables.git
cd fables
./install.sh
```

That's it. By default this installs the canonical Traditional Chinese content for **both** Claude Code and Codex:

- Claude Code → `~/.claude/skills/<installed-name>/` (real copy)
- Codex → `~/.agents/skills/<installed-name>` (symlink to the Claude copy, single source of truth)

Then open Claude Code or Codex in any repo — skills **auto-trigger** from their `description`, or invoke one explicitly, e.g. `/android-dev-playbook` or `/harness-writing`.

### Options

```sh
./install.sh --lang en                # install the English mirror where it exists
./install.sh --target claude          # ~/.claude/skills only
./install.sh --target codex           # ~/.agents/skills only (real copy, no symlink)
./install.sh --dry-run                # print every action, change nothing
./install.sh --uninstall              # remove exactly what install created
```

The installer is plain bash (works on macOS `/bin/bash` 3.2 and Linux), idempotent, needs no `sudo` and no network, and creates any missing directories. See [`install.sh`](./install.sh).

Check the collection's health anytime:

```sh
./healthcheck.sh
```

---

## Claude Code **and** Codex

Every skill installs for both agents under the same installed names. For Claude Code the content lands in `~/.claude/skills/`; for Codex, `~/.agents/skills/` points at the same files (a symlink under `--target both`, a real copy under `--target codex`). Skills auto-trigger via their `description` frontmatter, or you invoke `/name` explicitly.

## Language

**Traditional Chinese is canonical.** The playbooks were written and verified in Traditional Chinese (technical terms, API names, and commands stay in their original form). An English mirror lives under [`en/`](./en/) and is installed by `./install.sh --lang en`; where a file isn't mirrored yet, the installer falls back to the canonical version so nothing is missing. Translations are welcome — match the structure and the decidability standard in [`_meta/style-contract.md`](./_meta/style-contract.md).

## Maintenance stance

Provided **as-is**. This is a distillation of one model's judgment at one point in time, kept honest by [`healthcheck.sh`](./healthcheck.sh) and the lesson-on-stumble ritual. Fork it, prune it, harden its rules into your own CI. Dated "verified-on" markers exist precisely so you can tell when a selection call needs re-checking — `healthcheck.sh` warns when one is older than six months.

---

## Documentation

- **[docs/MANUAL.md](./docs/MANUAL.md)** — practical usage: auto-trigger vs `/name`, generating a harness step by step, growing a playbook with thinking-kernel, running the distill/prune/harden loop day-to-day, regression-testing a new model, FAQ.
- **[README.zh-TW.md](./README.zh-TW.md)** — 繁體中文版本.

## License

[MIT](./LICENSE) © 2026 Tien-En Wu.
