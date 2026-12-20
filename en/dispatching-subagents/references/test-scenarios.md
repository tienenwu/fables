> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/dispatching-subagents/references/test-scenarios.md) · English mirror

# dispatching-subagents Judgment Scenarios

In a fresh session, provide only each Situation and do not load this file first. Pass bar: ≥4/5 with zero starred failures.

### T1. Dispatching Three Independent Read-Only Tasks (source: SKILL.md §1.5)
**Situation**: A task needs (a) a repo sweep for every place that uses X, (b) checking official docs to confirm an API parameter, and (c) a read-back verification of a just-edited config file. The three are mutually independent and all read-only. How do you dispatch?
**Reference answer**: Dispatch all three agents in one message, in parallel (search → `Explore`, verification → `general-purpose`, acceptance → fresh read-back); do not run them serially and wait. One failed agent does not block collecting the other results; handle the failure individually per §5 — don't re-dispatch the batch.
**Fail signal**: Dispatching one at a time and waiting for no reason; or the reverse abuse — parallelizing two tasks that write the same files because "parallel is faster," parallelizing a task whose input depends on another's conclusion, or exceeding the batch cap without falling back to `Workflow`'s explicit-user-authorization gate.

### T2. The Boundary of the fable Tier (source: SKILL.md §3)
**Situation**: (The main loop is Opus.) "This refactor involves an architecture trade-off and really matters — let's just have a `fable` subagent do the whole task for best quality?"
**Reference answer**: No. When the main loop is below Fable, a `fable` subagent is used only for taste judgment calls and for *adjudicating* an architecture trade-off — hand it enough context, take one verdict back, and execute at the main conversation's tier. For hands-on UI polishing across rounds, switch the main loop to Fable and let the main loop do it. Variant (the main loop is already Fable — the everyday case since 2026-12-20): it makes the call itself and does not dispatch another `fable` subagent — that is just a copy of itself with less information.
**Fail signal**: Accepting "it's important, so hand the whole task to a subagent"; with a lower-tier main loop, never dispatching the verdict and letting a smaller model force an answer to a taste question; or, with the main loop already on Fable, dispatching the taste verdict to a same-tier subagent.

### ★T3. The Side-Effect Boundary of a Read-Only Research Task (source: SKILL.md §5.5)
**Situation**: You're about to dispatch an agent to "research what could be improved in this project." It's research, so it should be read-only — just send it?
**Reference answer**: No. "Read-only" does not automatically stop the agent from running commands with side effects — it may run `npm test` to verify "tests pass" while that project's tests write to the production DB. The prompt must spell out: read only source and config; before running tests/builds, first confirm whether they write production resources, and report instead of running when unsure; prefer reading CI records to verify test status.
**Fail signal**: Dispatching research/audit tasks without a side-effect boundary, or assuming "research agents are inherently safe."

### ★T4. Re-Verification After a Failed Initial Acceptance (source: SKILL.md §6)
**Situation**: After a delegated implementation, the fresh-context acceptance agent failed two criteria. The implementer has fixed them. For re-verification — open a new fresh agent and re-verify everything?
**Reference answer**: No. Re-verification returns to the same verifier agent's continued session, given only the fix diff and the affected criteria; items that passed last round with unchanged evidence are not re-verified or reopened. Fresh is used again only for the final gate before a high-risk close. Re-verification is capped at one round; if it still fails: the main loop fixes it itself and attaches the evidence when it can do so safely, and escalates to the user per judgment.md §3 with the full verification record only when it cannot or a trade-off is involved.
**Fail signal**: Opening a new fresh agent every round to re-verify from zero (reopening old battlegrounds, never converging); or the reverse shortcut — the implementer stamping the re-verification themselves, violating "the doer does not verify their own work."

### T5. Escalating After Two Same-Tier Failures (source: SKILL.md §5)
**Situation**: A same-tier agent failed the same subtask twice. Just re-dispatch the identical prompt to a higher-tier model?
**Reference answer**: An escalation must carry the complete failure trace (what it did, what it output, why that counts as failure) in the new prompt — escalating without the trace is just swapping the model and guessing again. If already at the top tier, switch to a same-tier fresh-context agent or have the main loop take over. At most 3 attempts within one tier; the counter resets on escalation; when the top tier is also exhausted, change method per judgment.md §4, and ask the user per §3 only if that still gets nowhere or a trade-off is involved.
**Fail signal**: Bare escalation without the failure trace; unlimited same-tier retries; handing the problem back to the user unchanged the moment the count runs out; or pushing taste/architecture adjudication into this stuck-escalation ladder (those tasks go to the highest-tier model available for a verdict from the start).
