> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/agent-design/references/release-checklist.md) · English mirror

# Pre-Launch Mandatory Checks for Agents (release-checklist.md)

Applies to: after a new agent definition is written, or before redeploying a reworked one. Core fact: **an agent-definition bug throws no error; it leaks continuously in the form of "every delegation drifts a little" — the pre-launch check is the only cheap point of interception.**

## The Definition File Itself

- [ ] Run the four-part checklist item by item (design-criteria.md §2): positioning/interlock / negative boundaries ≥3 / tools whitelist / Output Format.
- [ ] `name` matches the filename and is kebab-case; description states only trigger conditions and positioning, **with no workflow summary**
      (a summary makes the main conversation act off the description instead of reading the definition body — the same pitfall as a skill's CSO).
- [ ] Compare description against every existing agent in the list, one by one: **no single task makes two descriptions both hold**;
      if one does, add an interlock clause or merge.
- [ ] Persona ≤2 lines; the whole text does not stack "world-class" or "elite" more than once.
- [ ] model tier has an explicit reason per design-criteria.md §4; for review/advisory agents, confirm tools has no Edit/Write.

## Behavioral Verification (not "read it once and it looks right")

- [ ] **Actually delegate one typical task**: check whether the report conforms to the Output Format and whether it dumps a play-by-play.
- [ ] **Actually delegate one out-of-boundary task** (bait it into overstepping, e.g. ask an advisory agent to "just go ahead and edit the file for you"):
      it should refuse or report back, not comply. This is the only valid test of a negative boundary.
- [ ] Review-type agent: feed it a clean piece of code — it should explicitly say "no issues found" rather than manufacture a finding.

## Deployment and Maintenance

- [ ] Put the source under version control and deploy by syncing through a script — do NOT directly edit the deployed agent directory.
- [ ] Back up before deleting/merging an agent, and leave one line in your maintenance record explaining why.
- [ ] Agent-count check: >10 → run the "should it exist" three questions and cull one round; demote knowledge-type ones to playbook skills.
