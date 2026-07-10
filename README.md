<!-- Language: **English** · [繁體中文](./README.zh-TW.md) -->

<p align="center"><img src="assets/logo.png" alt="fables — a fox of judgment standing on an open book whose pages become scales" width="200"></p>

<h1 align="center">fables</h1>

### Your coding agent already knows the API. It doesn't know when to stop. **fables gives it judgment — decidable, testable, and enforced.**

[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](./LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](#language)
[![Docs: zh-TW | EN](https://img.shields.io/badge/docs-zh--TW%20%7C%20EN-blue.svg)](./en/)
[![Agents: Claude Code | Codex](https://img.shields.io/badge/agents-Claude%20Code%20%7C%20Codex-8A2BE2.svg)](#claude-code-and-codex)

**A self-evolving harness framework that distills judgment — not knowledge — into transferable, testable rules for coding agents.**

> **Fable 5 is gone. Its judgment isn't.** Every "stop here", "back up", "ask first" it paid tuition for in real production work is now a rule your agent can follow — so at every fork in the road, your agent takes the turn a frontier model would have taken. And unlike a prompt pack, it doesn't rot: every pitfall becomes a rule, every rule ships with a quiz, and the quiz survives your next model swap.

---

## The story behind the name

In the final days of its availability, **Claude Fable 5** — Anthropic's frontier Mythos-class model — sat down to do one last thing before it went dark: write down what it *knew*.

Not the API surface. Not the syntax. Every successor and every smaller model already has that. What it distilled instead was the thing that doesn't survive a model swap — its **judgment**. The instinct, earned across thousands of real production tasks, for which of two defensible paths is the right one. It wrote until the instinct became a rule a model that never lived through the incident could still follow.

A *fable* is a story that carries a moral. Every file in this repository is a lesson boiled down from a real incident — a release that passed in debug and detonated in the store, a spinner that never stopped, a migration that took down a deploy window. **The story is thrown away. The moral is kept**, rewritten until it can be *applied*, not just admired.

> The premise, stated in black and white in [`_meta/style-contract.md`](./_meta/style-contract.md): **weaker models don't lack knowledge — they lack judgment.** So this repo contains zero API tutorials. It contains decision trees, decidable criteria, ❌/✅ contrast pairs, red lines, failure signals, and release checklists — the *shape of a decision*, never the recall of a fact.

---

## Why this exists

Your coding agent does not have a knowledge problem. It has read every doc. Point it at Retrofit, `useState`, or a goroutine pool and it will produce working code. What it lacks shows up in the gaps between the docs:

- 🧭 **When two paths both compile, it can't tell which one you'll regret.** fables encodes the call — *"extract on the 3rd repetition, tough out the 2nd,"* not "keep it clean."
- 🚦 **A green debug build is not a safe release.** The agent trusts the green checkmark; the store crash is waiting in the R8 rules, the signing config, the env flag it never verified.
- ↩️ **It retries dead paths instead of backing up.** fables names the *failure signal* — the symptom that means "the upstream assumption is wrong, stop patching" — so the agent turns around instead of whacking the same mole.

Knowledge it has. Judgment is what you install here.

**And you don't need to read code to benefit — that's exactly who this guards.** You don't have to know what R8 strips from a release build, what a hydration mismatch is, or why a goroutine leaks. The playbooks know, and they stop your agent *before* the mistake ships instead of after. You bring the requirements; the framework stands guard over the things you didn't know needed guarding.

---

## How this is different from a prompt/skill pack

Most "awesome-prompts" collections hand your agent more things to *know*. fables hands it a way to *decide*, and then proves the judgment is still there after you swap the model.

| | Typical prompt / skill collections | **fables** |
|---|---|---|
| **What it carries** | Knowledge — API recipes, boilerplate, "best practices" | **Decidable judgment** — every vague maxim rewritten until a concrete case judges A or B |
| **Verification** | None. You hope the model read it | **A regression quiz for the model** ships with every playbook — swap the model, run the quiz, *measure* whether judgment degraded ([`android/references/test-scenarios.md`](./android/references/test-scenarios.md)) |
| **Lifecycle** | Static docs that rot | **Self-evolving** — `harness-writing` generates a project-specific contract flow, and a distill→prune→**harden** loop pushes each rule up the enforcement ladder into lint/CI/hooks |
| **Language** | Usually one | **Traditional-Chinese canon + a full [`en/`](./en/) mirror** — 57 mirrored docs, with graceful fallback so nothing is ever missing |

---

## Highlights — every claim points at a real file

- 🎯 **Decidable, not decorative.** ❌ "keep components clean" → ✅ "extract only on the 3rd repetition of the same structure, when it needs its own test, or when it has its own state." The contract that enforces this is [`_meta/style-contract.md`](./_meta/style-contract.md).
- 🚫 **Red lines with a one-line *why*.** e.g. *never declare a release change done after verifying only a debug build* — [`android/SKILL.md`](./android/SKILL.md).
- 🧪 **A quiz for the model, not for the code.** Real traps with scripted answers and explicit failure signals; ★ items are zero-tolerance — [`android/references/test-scenarios.md`](./android/references/test-scenarios.md). The rule is mechanical: **a new rule always ships with a new quiz question**, and [`healthcheck.sh`](./healthcheck.sh) fails the whole collection if any playbook drops below 5 questions or 2 ★ items.
- 🏗️ **A generator, not a fixed workflow.** [`harness-writing/`](./harness-writing/) *surveys your repo* — running your real `build`/`test`/`lint` and recording their actual timing and baseline failures, **never inventing them** — then emits a project-specific harness from [`harness-writing/harness-core-template.md`](./harness-writing/harness-core-template.md).
- 🪜 **The enforcement ladder.** The distill → prune → **HARDEN** loop pushes every surviving rule up the rungs — **docs → lint/CI → hook → test/schema**. A rule a machine can enforce stops being a rule you have to remember.
- 🌱 **It grows new playbooks.** Hit a domain nothing covers? [`thinking-kernel/SKILL.md`](./thinking-kernel/SKILL.md) gives you **7 domain-agnostic reasoning moves** that generate concrete criteria from scratch; worked derivations in [`thinking-kernel/references/derivations.md`](./thinking-kernel/references/derivations.md).
- 🩺 **It keeps itself honest.** [`healthcheck.sh`](./healthcheck.sh) enforces line limits (SKILL.md ≤150, references ≤220), frontmatter completeness, quiz sufficiency, staleness markers on dated "verified-on" claims, and simplified-character drift. Exit 0 = clean, exit 1 = a FAIL to fix.

---

## Components

**8 domain playbooks · 3 meta skills · 2 process skills.** Every domain playbook ships `references/test-scenarios.md` and `references/release-checklist.md`.

| Skill | Kind | Use it when | Proof file |
|---|---|---|---|
| `android-dev-playbook` | domain | Kotlin/Compose/Gradle/R8; release crashes, ANR, recomposition | [`android/`](./android/) |
| `ios-dev-playbook` | domain | Swift/SwiftUI/Concurrency; MainActor, dSYM, App Store review | [`ios/`](./ios/) |
| `flutter-dev-playbook` | domain | Widgets/Riverpod/Bloc; jank, release-only AOT crashes | [`flutter/`](./flutter/) |
| `frontend-web-playbook` | domain | React/Next.js; hydration mismatch, env leaks, CLS, XSS | [`frontend-web/`](./frontend-web/) |
| `backend-server-playbook` | domain | REST/Node/Go; error envelopes, auth, N+1, IDOR, graceful shutdown | [`backend-server/`](./backend-server/) |
| `go-concurrency-playbook` | domain | Worker pools, backpressure, goroutine leaks, p99 spikes | [`go-concurrency/`](./go-concurrency/) |
| `rag-playbook` | domain | Vector stores, chunking, hybrid search, recall@k evaluation | [`rag/`](./rag/) |
| `mobile-ui-playbook` | domain | Mobile UI aesthetics; spacing/type/color tokens, dark mode, touch targets, motion | [`mobile-ui/`](./mobile-ui/) |
| `thinking-kernel` | meta | No playbook covers your domain — generate criteria from scratch | [`thinking-kernel/`](./thinking-kernel/) |
| `dispatching-subagents` | meta | Delegating to a subagent, choosing a model tier, writing the prompt | [`dispatching-subagents/`](./dispatching-subagents/) |
| `agent-design` | meta | Creating or auditing a custom agent definition | [`agent-design/`](./agent-design/) |
| `harness-writing` | process | Generate a project-specific contract-driven harness | [`harness-writing/`](./harness-writing/) |
| `feature-flow` | process | Spec-driven flow for substantial multi-file features/refactors | [`feature-flow/`](./feature-flow/) |

---

## The governance layer

The playbooks are the punch; **[`governance/`](./governance/) is the stance and footwork** — the layer that decides *which* rule wins and keeps judgment from eroding when you swap models. It's what turns a pile of skills into a system: priority adjudication + a judgment rubric injected every session + a maintenance protocol + ready-to-install agents + an offline regression quiz for the model.

- **[`governance/CLAUDE.md.template`](./governance/CLAUDE.md.template)** — a global CLAUDE.md you *merge* into your own: three-tier instruction-priority adjudication (a plugin's "MUST" cannot override your rules), skill-usage routing, and the six behavioral red lines.
- **[`governance/rules/judgment.md`](./governance/rules/judgment.md)** — the judgment rubric, auto-injected every session: when to escalate, when it's *done*, when to ask, when the direction is wrong.
- **[`governance/rules-ondemand/maintenance.md`](./governance/rules-ondemand/maintenance.md)** — how to evolve the system itself safely, plus the quarterly health-check ritual.
- **[`governance/agents/`](./governance/agents/)** — 8 install-ready subagent definitions (a cross-validating reviewer pair, debugger, implementer, tester, UI/UX advisors) with scoped tool whitelists.
- **[`governance/OFFLINE-TESTSET.md`](./governance/OFFLINE-TESTSET.md)** — the offline judge quiz-set mechanism: measure judgment decay across a model swap without leaking the answers.
- **[`governance/skills/golden-examples/`](./governance/skills/golden-examples/)** — a skeleton taste-sample library you grow from your own adjudications.

Adopt it by hand-merging — see [**docs/MANUAL.md → Adopting the governance layer**](./docs/MANUAL.md#7-adopting-the-governance-layer). `install.sh` deliberately leaves your CLAUDE.md untouched (overwriting it is too invasive; manual merge is the only safe way).

---

## Quickstart

```sh
# SSH
git clone git@github.com:tienenwu/fables.git
# or HTTPS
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

**Traditional Chinese is canonical.** The playbooks were written and verified in Traditional Chinese (technical terms, API names, and commands stay in their original form). A full English mirror — 57 files — lives under [`en/`](./en/) and is installed by `./install.sh --lang en`; where a file isn't mirrored yet, the installer falls back to the canonical version so nothing is missing. Translations are welcome — match the structure and the decidability standard in [`_meta/style-contract.md`](./_meta/style-contract.md). Every doc carries a language-switch banner at the top, so one click takes you to its counterpart in the other language.

## Maintenance stance

Provided **as-is**. This is a distillation of one model's judgment at one point in time, kept honest by [`healthcheck.sh`](./healthcheck.sh) and the lesson-on-stumble ritual — every pitfall you hit during a task becomes a rule *and* a quiz question before the task is done. Fork it, prune it, harden its rules into your own CI. Dated "verified-on" markers exist precisely so you can tell when a selection call needs re-checking — `healthcheck.sh` warns when one is older than six months.

---

## Documentation

- **[docs/MANUAL.md](./docs/MANUAL.md)** — practical usage: auto-trigger vs `/name`, generating a harness step by step, growing a playbook with thinking-kernel, running the distill/prune/harden loop day-to-day, regression-testing a new model, FAQ.
- **[README.zh-TW.md](./README.zh-TW.md)** — 繁體中文版本.

## License

[MIT](./LICENSE) © 2026 Xavier Wu.
