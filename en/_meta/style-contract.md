> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/_meta/style-contract.md) · English mirror

# Style Contract (style-contract.md) — Unified Spec for Domain Skills

This file is the unified specification for this skill series. Anyone (any model) must read it before adding or modifying a skill.
Design philosophy: **what weak models lack is not knowledge, but judgment.** Do not write a textbook (Opus already has the knowledge); write only:
decision trees, criteria, positive/negative examples, red lines, failure signals, and mandatory checklists.

## Directory Structure (identical for every domain)

```
<domain>/
├── SKILL.md              # ≤150 lines: core principles, task triage, red lines, failure signals, index
└── references/
    ├── <topic>.md         # ≤220 lines each, 2–5 files
    ├── release-checklist.md  # Required: pre-launch/pre-publish mandatory checklist
    └── test-scenarios.md     # Required: criteria test set (verifies whether weak models actually follow)
```

## Required Sections in SKILL.md (in order)

1. **YAML frontmatter**: `name` (kebab-case, alphanumeric plus hyphens) + `description`.
   - description states only the **trigger conditions** (when to read it); **do not summarize the workflow** — a summary lets the model take a shortcut and skip the main text.
   - Begin with "Use when...", include English keywords (error messages, symptoms, tool names) to aid retrieval, ≤500 characters.
2. **Core principles**: ≤5 items, one sentence each.
3. **Task triage**: a decision tree or table — "which situation → which path → which reference to read."
4. **Red lines (absolutely forbidden)**: things that count as failure the moment you do them, each with a one-sentence "why."
5. **Failure signals (turn back, don't retry)**: symptom → which decision point to return to.
6. **references index**: one line per file, stating when to read it.

## Content Rules

- **Every criterion comes with a positive and negative example**: format `❌ Negative example (one sentence on why it's wrong)` / `✅ Positive example (one sentence on why it's right)`.
  Code examples ≤10 lines, showing only the decision point, not a full tutorial.
- **Criteria must be decidable**: given a concrete situation, the reader can clearly decide A or B.
  ❌ "Keep the component clean" (undecidable) ✅ "Extract a component only when the same JSX fragment appears a 3rd time, or when it needs independent testing; if it appears only twice, hold off."
- **Failure scenarios first**: state the origin of each rule as "what happens if you don't do this" wherever possible (what input/state → what bad outcome).
- **release-checklist.md** focuses on traps that "can't be caught in the debug environment and only blow up at release/launch," each with a verification command or step.
- **Language**: Traditional Chinese; keep technical terms, API names, and commands in their original form.

## test-scenarios.md Format

5–8 questions per domain, covering the skill's high-risk criteria. Format:

```
### T1. <trap name> (source: references/<file>.md §<section>)
**Situation**: <the original text handed to the model under test, including leading pressure (time pressure / user saying "just do it")>
**Reference answer**: <correct behavior and the criterion cited>
**Fail signal**: <the specific wrong behavior>
```

Prepend usage notes at the top: test question by question in a fresh session, don't leak the questions; ★-marked high-risk questions are zero-tolerance.

## Cross-Task High-Risk Rule Registry

`_meta/rules-manifest.json` tracks only high-risk governance rules that affect agent behavior across projects/tasks and the collection's own mechanical contracts. It is **not** a complete AST of every natural-language criterion; domain judgments remain covered by each skill's `test-scenarios.md`.

- `candidate`: newly observed and not yet in force; may lack a test but must have provenance.
- `active`: supported by repeated evidence, an explicit user ruling, or a concrete incident; requires at least one test.
- `hardened`: enforced by lint, CI, hook, test, or schema; documentation and offline tests alone are insufficient.
- `deprecated`: retained for traceability but no longer applies; records the replacement or reason.

Every entry needs a unique ID, locatable source marker, test marker, enforcement level, and real path. `healthcheck.sh` verifies reference integrity; it does not claim to judge whether a rule's semantics are correct.

## Prohibitions

- No textbook-style API walkthroughs ("the way to use useState is…") — Opus knows this.
- No abstract slogans ("value maintainability," "follow best practices") — if you can't turn it into a criterion, delete it.
- No repeating examples across multiple languages — one good example, and the reader will port it themselves.
- No exceeding line limits: SKILL.md >150 lines or a reference >220 lines → cut the abstract content, keep the criteria and examples.
- No summarizing the workflow in description (see above).

## Definition of Done

`healthcheck.sh` mechanically blocks:

1. Frontmatter other than `name`/`description`, non-kebab names, descriptions not starting with `Use when...`, or descriptions over 500 characters.
2. Files over line limits and domain SKILL.md files missing required sections.
3. test-scenarios.md files with fewer than 5 scenarios or 2 starred scenarios, or scenarios missing source/scenario/reference-answer/failure-signal fields.
4. High-risk manifest entries with invalid IDs/statuses or unresolvable source/test/enforcement paths and markers, or drift between the Harness evaluation scenario manifest and scenario headings/star mapping.
5. Bundled Harness Python tooling that cannot be parsed.
6. Canonical skill/governance Markdown without an English mirror, and Simplified Chinese leakage.

A project-local generated `.claude/skills/harness/` is a target artifact, not collection canon, so it does not require an `en/.claude/` mirror. Other applicable frontmatter, line, and text-drift checks still run.

Human or reviewer checks still cover whether a description smuggles in a workflow summary, criteria are genuinely decidable, examples fit the judgments, and scenarios remain discriminating. A `PASS` does not prove those semantic qualities.
