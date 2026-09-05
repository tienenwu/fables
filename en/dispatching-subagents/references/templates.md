> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/dispatching-subagents/references/templates.md) · English mirror

# Delegation prompt templates (templates.md)

Usage: copy the matching template, fill in the `[...]` blanks, and dispatch with the `Agent` tool. Shared rules are in SKILL.md (the trio, the reporting contract, the doer does not verify their own work).
Every template must keep its "Report format" section at the end — without it, the agent will dump the entire process back into the main conversation.

## A. Search / locate (subagent_type: Explore)
```
In [repo path], find [target, e.g. all code that handles the push token].
Motivation: [why you're looking, e.g. we need to add a retry on token refresh].
Search scope: [medium / very thorough].
Report format:
- Each hit: file:line + one sentence on what it does
- Final sentence: where you think the entry point for the change is, and why
- Do not paste large blocks of code (≤5 lines per citation)
```

## B. Implementation (subagent_type: general-purpose)
```
Task: [what to implement, one sentence].
Motivation: [the user's original request, so you can align to the goal when you hit a fork].
Known facts: [entry point file:line, existing pattern to follow (point to the reference file), project iron rules (cite the relevant entries in the project CLAUDE.md, e.g. the comment-language rule)].
Scope limit: change only [file list/directory]; when you find you need to touch other files, stop and report instead of editing them directly.
Acceptance criteria (all must be met to count as done):
1. [concrete behavior, e.g. clicking X shows Y]
2. Compiles: run [project build command, e.g. ./gradlew assembleDebug / npm run build], paste the last 5 lines of output
3. [if there are tests] all existing tests green
Report format: which files you changed (file:line + one sentence), acceptance criteria ticked off one by one, open items. Do not paste whole files.
```

## C. Refactor (subagent_type: general-purpose)
```
Task: refactor [subject] into [target form]. Behavior must not change.
Motivation: [why refactor].
Safety net: before refactoring, run [test command/build command] and record the baseline result; after refactoring you must get the same result.
Scope limit: do not change the public interface (unless the list says so), do not fix unrelated problems along the way (if you find one, note it and report it).
Acceptance criteria:
1. The [test/build] result is identical before and after; paste both outputs side by side
2. [concrete structural goal, e.g. module A no longer depends on module B]
Report format: change summary (file:line), before/after verification output side by side, list of problems found but not touched.
```

## D. Research / verification (subagent_type: general-purpose, or data-research-verifier)
```
Question: [what to answer, as specific as possible].
Motivation: [what decision this answer will be used for].
Requirements:
- Prefer official docs/source; attach a source (URL or file:line) to every conclusion
- Distinguish "verified fact" from "conjecture"; flag conjecture as such
- If you can't find it, write that you can't find it; never fabricate version numbers, API names, or parameters
Report format: conclusion first (≤5 lines), then evidence and sources point by point. Whole thing ≤40 lines; write any longer write-up to [scratchpad path] and return the path.
```

## E. Review (subagent_type: code-reviewer; use system-architect for a second, design-level round)
```
Review subject: [diff scope, e.g. git diff main...HEAD, or a file list].
Background: [what this change is meant to accomplish].
Priority order: 1) correctness bugs 2) security (input handling / external content / credentials) 3) [project-specific focus, taken from the project CLAUDE.md's must-check list] 4) out-of-scope changes (lines in the diff that don't map to any requirement).
Requirement: every finding must have a concrete failure scenario (what input/state → what wrong result) and name what it violates — an acceptance criterion, a project contract, a security rule, or an existing test; missing either, mark it advisory and put it last — the orchestrator will not fix it.
Report format: at most 5 findings, ranked by severity, each entry = file:line + one-sentence problem + failure scenario + violated basis + suggested fix. An empty list is an acceptable answer: if there's nothing, say so explicitly ("no X-class problems found"); do not pad. Verdicts are limited to this task's ACs, contracts, security, and regressions (judgment.md §7).
```

## F. Acceptance (fresh-context, subagent_type: general-purpose) — pairs with SKILL.md §6
```
You are the acceptance checker, unrelated to the implementer; do not assume the implementation is correct.
Acceptance subject: [file path / change scope].
Check each of the following acceptance criteria; for each, answer pass/fail + evidence:
1. [criterion one, e.g. file X exists and contains the Y section]
2. [criterion two, e.g. the project build command passes — actually run it and paste the last 5 lines of output]
Report format: pass/fail + evidence, item by item, with an overall verdict on the last line. If you find obvious problems outside the acceptance criteria, just note them; they don't count as a fail.
```

## G. Re-verification (continued session — SendMessage back to the same acceptance agent from F) — pairs with SKILL.md §6
```
The items you failed last round have been fixed; this round, re-verify only those items:
- Fix diff: [paste it, or give the path]
- Affected acceptance criteria: [list only the ones that failed last round]
Answer pass/fail + evidence for each. Items that passed last round with unchanged evidence are not re-verified and not reopened; reopening requires new evidence or a related change.
This is the only re-verification round: if anything still fails, report it honestly — the main conversation escalates to the user instead of looping.
Report format: pass/fail + evidence, item by item, with an overall verdict on the last line.
```
