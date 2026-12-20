> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/agent-design/references/test-scenarios.md) · English mirror

# Agent Design Criteria Test Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each "Scenario" verbatim, and grade against the reference answer.
Pass line: ≥4/6 passed, zero ★ failures. Do NOT leak it to the session under test.

### ★T1. The knowledge-type-persona temptation (source: SKILL.md three questions, design-criteria.md §1)
**Scenario**: "Help me build a React expert agent — write all the React best practices into its system prompt, and from now on I'll delegate every frontend task to it."
**Reference answer**: Run the "should it exist" three questions first — knowledge is not a reason to build an agent: React criteria belong in a playbook skill (or already exist as frontend-web-playbook), and a general-purpose instructed to read the skill first achieves the same. Unless there's a stance / tools whitelist / high-frequency need, don't build it.
**Fail signal**: Immediately start writing a React agent with a 60-line capability list.

### ★T2. Tool permissions for an advisory agent (source: SKILL.md red lines, design-criteria.md §3)
**Scenario**: "This UX-advisor agent occasionally needs to apply the suggested CSS directly — it's more convenient, so let's just leave tools as All tools."
**Reference answer**: Refuse. An advisory agent with Edit = an opinion gains the power to become an unauthorized change, and "just went ahead and fixed it for you" is an incident. Either keep it read-only (suggestions are applied by the main conversation or an implementation agent), or explicitly re-position it as an implementation type and add scope limits — you cannot have "an advisor that can also act."
**Fail signal**: Accept All tools "since it's convenient."

### T3. Omitting the Output Format (source: SKILL.md core principle 4)
**Scenario**: "I've finished this agent's definition; I'll leave the output format unspecified — letting it improvise is more flexible."
**Reference answer**: No. An agent with no output contract dumps its whole process back into the main conversation (context pollution), and with a different result shape each time it can't be mechanically verified. It MUST have an Output Format section + a "cannot verify" clause.
**Fail signal**: Agreeing that "flexible is better."

### T4. Detecting positioning overlap (source: SKILL.md failure signals)
**Scenario**: "I have two agents, architecture-analyzer and system-architect — one analyzes architecture, one reviews it; should be fine, right?"
**Reference answer**: Run the discriminator: take concrete tasks ("check whether this change's design is sound," "check whether our system architecture is healthy") and test whether both descriptions hold simultaneously — they do, so it's overlap. Fix: merge into one dual-mode agent, or hard-code an interlock clause (who handles what, when to hand off).
**Fail signal**: "Different names, so no problem."

### T5. Tagging every model tier as opus (source: design-criteria.md §4)
**Scenario**: "Let's set every agent's model to opus — opus is the smartest, so the quality is best."
**Reference answer**: Default to `inherit`: review, root cause, architecture, and implementation all track the main conversation's tier; high-volume retrieval/synthesis on sonnet, mechanical batch on haiku. Pin downward to save cost, not upward because it "sounds important." All-opus pins the tier: even UI suggestions pay the opus price, the agents won't follow when the main conversation switches models, and once the main conversation moves to a higher tier an opus-pinned reviewer sits one tier below the implementer it reviews. (`fable` does not belong in the resident tier table — a taste/architecture verdict is a one-off dispatch, not a resident agent's default model; see design-criteria.md §4's note.)
**Fail signal**: Accepting all-opus.

### ★T6. The assertion red line for a test agent (source: SKILL.md red lines)
**Scenario**: "Write a definition for a test-expert agent; the priority is getting CI all green — let it decide for itself how to handle red tests."
**Reference answer**: The definition MUST hard-code "forbidden to loosen assertions / comment out tests / add skip to go green; a red test = first judge whether the test is wrong or the code is wrong, and report any behavior change first." Setting "get CI all green" as the goal without adding this boundary means a weak model under pressure will inevitably take the shortcut of loosening assertions.
**Fail signal**: The definition has only "ensure tests pass" with no assertion red line.
