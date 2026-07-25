> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/governance/rules-ondemand/maintenance.md) · English mirror

# Maintenance protocol (maintenance.md) — how a future session safely updates this system

## You may change on your own (no need to ask the user)
- **Append** an entry to the "Lesson log" at the bottom of this file (format below).
- Update factual memory in the memory directory (`~/.claude/projects/.../memory/`) — that's its job.
- Fix a **proven-wrong fact** in a rules/ file (e.g. a tool parameter changed, a path no longer exists); before changing, copy the old sentence into the lesson log to leave a trace.
- **Add** a template to the delegation-templates file (the `dispatching-subagents` references) — don't change existing templates.

## Ask the user before doing
- Deleting or reversing any existing rule (including ones that "look outdated" — ask first).
- Changing the instruction priority or the skill-usage rules (the first two sections of CLAUDE.md).
- Changing `settings.json` / `settings.local.json` (incl. enabledPlugins, permissions).
- Changing a project CLAUDE.md's red lines and release must-check list.
- Any action at the "rewrite the whole file" level.

## Standard file-editing procedure
1. Back up: `cp file ~/.claude/rules/_backup_filename.YYYYMMDD` (no need to re-back-up for multiple edits the same day).
2. Use Edit for the minimal change; don't re-flow the formatting while you're at it.
3. Read-back verification (dispatch a fresh agent, or at least re-read the changed section).

## Periodic health-check ritual (once a quarter, or on a model swap / major version; guards against "silent staleness")
1. Run `<repo>/healthcheck.sh` (line limits, frontmatter, domain sections, scenario shape/count, rule-manifest references, English mirrors, Simplified Chinese, staleness markers) — not passed until FAIL is zero; it does not validate rule semantics. Also run `./healthcheck.sh --check-deployed` to verify section-level sync from the repo templates to your live `~/.claude/` copies (WARN only; a live copy is expected to carry extra personal content, which is not drift).
2. Draw 3 questions from the skills' test-scenarios (at least 1 ★) and test the current primary model, fresh session, no leaking.
3. `rg '查證日期' <repo>` lists every staleness marker; dispatch an agent to re-verify the expired selection calls (the criteria layer usually holds; product names go stale).
4. Lesson log >15 entries → archive; agents >10 → run the agent-design three-question cull.
5. Contract-lifecycle audit: sample recent candidates; promote only after repetition, user ruling, or incident evidence. Harden active rules that can move to hook/lint/CI/test/schema; mark stale rules deprecated with a replacement.
6. Record the result as one line in the lesson log (date + model + health-check result + sampled score).

## Where lessons get written back
- **Project-specific facts** (API behavior, build traps) → the memory directory, one file per thing, and update the MEMORY.md index.
- **Cross-project method lessons** (delegation failure patterns, verification holes) → the "Lesson log" at the bottom of this file.
- Hitting the same lesson a 2nd time → promote it to candidate; propose writing it into judgment.md or `dispatching-subagents` and ask the user. Cross-task high-risk rules also register source, tests, and enforcement in `_meta/rules-manifest.json`.

## Rule and Contract Lifecycle

- `candidate`: one observation or inference; informative, not binding. Requires provenance, scope, and date.
- `active`: repeated observation, explicit user ruling, or incident evidence. Requires an executable check/test.
- `hardened`: lint/CI/hook/test/schema exists and its location is recorded.
- `deprecated`: obsolete or replaced; retains reason and replacement ID instead of silent deletion.

`healthcheck.sh` validates manifest-reference integrity, not natural-language correctness. Promotion still needs non-author read-back; without fresh-review capability, disclose the limitation and ask the user.

## Lesson-log format (3 lines per entry; trim if longer)
```
- [YYYY-MM-DD] Context: one sentence. Mistake: what was done, where it broke. Rule: how to do it differently next time (one executable sentence).
```

## Bloat control (check while appending each lesson)
- Global CLAUDE.md > 80 lines, or any rules/ file > 200 lines → time to trim: merge duplicates, push detail down into referenced files, propose to the user then execute.
- Lesson log > 15 entries → archive the already-promoted ones or those not re-hit in over 6 months to `~/.claude/rules/_archive_lessons.md`.
- Trimming principle: delete "abstract slogans," keep "criteria + examples." Before deleting any rule, confirm it isn't the product of a real past pitfall (check the lesson log and backups).

---

## Lesson log
(This section starts empty — it's meant to be filled from your own real tasks. Each time you hit a repeatable
pitfall, append one entry before wrapping up. The format example below is illustrative only, not a real entry;
delete this line together with the example before you file your first real one.)

- [2026-01-15] Context: dispatched an agent for a "read-only research" task but let it run a test command that writes data. Mistake: the delegation prompt didn't delimit which verification commands have side effects. Rule: when dispatching a research/audit task, the prompt must spell out "read-only; before running tests, confirm whether the tests write to real resources; if unsure, report and don't run."
