> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/agent-design/references/design-criteria.md) · English mirror

# Agent Design Criteria — Detailed Rules (design-criteria.md)

Applies to: writing a new agent definition, auditing an existing one, choosing tools/model.

## 1. Adjudicating the "Should It Exist" Three Questions

**Discriminator: an agent's value = a hardened "stance" + a machine-enforced "boundary" + amortized "repeat cost." Knowledge is not a reason.**

- Knowledge (how to write in some framework, best practices for some domain) → put it in a playbook skill; any agent can be instructed to read it.
- Stance (a reviewer's distrust, a verifier's "try to break it," a researcher's "if I can't find it I say I can't find it") → worth hardening into an agent, because a stance is only stable at the system-prompt layer.
- ❌ `japanese-rental-property-expert` if it merely "knows Japanese real estate" → knowledge-type, should be a skill. But if it hardens the stance "every number must carry a source, distinguish fact from inference" + a read-only whitelist → it can be an agent (after trimming down).
- ✅ Culling test: if, with the proper nouns removed, the description reads like "an assistant that can write code" → no difference from general-purpose → delete it.

## 2. The Four-Part Checklist (tick each item when auditing)

| # | Check | Pass standard | Common failure |
|---|--------|----------|-----------|
| 1 | One-sentence positioning | Can state "who it interlocks with / hands off to" (e.g. code-reviewer ↔ system-architect) | Only a pile of adjectives (thorough, expert, professional) |
| 2 | Negative boundaries | ≥3 adjudicable "do NOT do X" clauses | Zero clauses; or an un-adjudicable line like "avoid over-complexity" |
| 3 | tools whitelist | frontmatter has `tools:` and it's the minimal set to finish the task | Field missing (= All tools) |
| 4 | Output contract | Has an Output Format section + a "cannot verify" clause | No format; or just "produce a clear report" |

**Bonus items** (above the pass line): an honesty clause ("if it's clean, say so; don't manufacture problems"), an escalation clause ("stop and report after 2 failures; don't attempt a third").

## 3. Tools Least-Privilege Table

| Agent type | Give | Withhold | Why |
|-----------|-----|------|--------|
| Review/advisory (reviewer, advisor) | Read, Grep, Glob, Bash (run tests/lint for evidence) | Edit, Write | An opinion should not have the power to become a change |
| Research/verification | Read, Grep, Glob, WebSearch, WebFetch, Write (report file only) | Edit | Verification doesn't modify project files |
| Implementation | Full set | — | Getting hands dirty needs the full set; boundaries come from negative clauses and scope limits |
| Knowledge consultation | Read, WebSearch, WebFetch | Edit, Write, Bash | Consultation doesn't touch the system |

- ❌ ux-improvement-advisor with All tools — an "advisory" agent that can directly edit UI files; the day it "just went ahead and fixed it for you" is the day you have an incident.
- ✅ A reviewer with `tools: Read, Grep, Glob, Bash` — it couldn't change anything even if it wanted to; the boundary is at the permission layer, not the self-discipline layer.

## 4. Model Tier Assignment (frontmatter `model:`)

| Value | For | Criterion |
|-----|------|------|
| `inherit` | Default: review adjudication, root-cause diagnosis, architecture review, implementation, test writing, UI output | Tracks the main conversation's tier — upgrades when the main conversation does |
| `sonnet` | Retrieval/synthesis, formatting output | Clear procedure, low judgment density, high volume |
| `haiku` | Mechanical batch work on a verified pattern | Almost no judgment needed |

- Changed 2026-12-20: high-judgment roles (review, root cause, architecture) used to be pinned to `opus`. Once the main loop moved to the higher-tier Fable, a pinned `opus` left the reviewer one tier below the implementer it reviews, so they became `inherit`. Pin a lower tier only when you are sure you want "cheaper than the main loop."
- ❌ 10 of 11 agents tagged `opus` — even UI suggestions pay the opus price, and when the main conversation switches models the agents don't follow.
- ✅ Judgment roles and implementation roles both inherit, high-volume retrieval/synthesis on sonnet, mechanical batches on haiku — pin downward to save cost, don't pin upward because it "sounds important."
- `fable` (the most expensive) **does not belong in this resident tier table**: a taste/architecture "adjudication" is a one-off dynamic dispatch, and each call is the most expensive — setting it as a resident agent's default model means paying the adjudicator price on every call. For a taste/architecture verdict → if the main loop is already Fable it decides itself; on a lower tier, dispatch a `fable` subagent or temporarily switch the main loop (see skill `dispatching-subagents` §3); resident agents still pick a tier from the table above.

## 5. Paired Examples (from real definition files)

**✅ Good: the key lines of code-reviewer**
- "You are the FIRST reviewer…the system-architect agent reviews the same change from a design perspective. **Stay in your lane**…mention architectural smells briefly and **defer them to system-architect**." — positioning + interlock + handoff, all in one passage.
- Output Format includes a "concerns to hand off to system-architect" clause and a "cannot verify" clause — turning uncertainty into structured output instead of feigning omniscience.
- "Never approve code you have not actually read." — an adjudicable red line.

**❌ Bad: ui-design-expert before rewrite**
- "You are an elite UI/UX design expert with deep knowledge of…" followed by 60 lines of capability list — all "what it can do," zero "what it does NOT do."
- No tools field → an advisory agent that can nonetheless Edit.
- No Output Format → every delegation comes back as free-form long-form prose.

## 6. Definition-File Structure Template (copy verbatim when creating)

```markdown
---
name: <kebab-case>
description: <trigger conditions and positioning, including interlock targets; do NOT summarize the workflow>
tools: <minimal set, comma-separated>
model: <inherit|sonnet|haiku, per §4>
---
You are <one-line persona>. <One-line positioning and interlock: you own X, hand Y off to Z>.

## Boundaries (read this section first)
- Do NOT do <…> (≥3 clauses, adjudicable)
- <Escalation clause: under what condition to stop and report>

## Method
<3–6 steps, including "which playbook skill to read before starting" if applicable>

## Output Format
<Structured template, MUST include a "cannot verify" clause>

<One honesty clause: if it's clean, say so / if you can't find it, say you can't find it>
```
