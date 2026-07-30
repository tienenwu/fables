> 🌐 [繁體中文正本](https://github.com/tienenwu/fables/blob/main/harness-writing/references/evaluation-protocol.md) · English mirror

# Harness Evaluation Protocol

This protocol separates two questions: whether a model follows Harness criteria, and whether Harness actually reduces defects or rework. Process compliance is not effectiveness.

## Behavioral Regression

1. Pin and record the exact model build and system context. Mark the experiment incomplete when tooling cannot expose them; a custom model label is not a substitute. Baseline omits Harness; treatment loads the tested version.
2. Use a different fresh session for every scenario and condition. Never expose reference answers or previous outputs.
3. Before dispatch, the runner computes the authoritative file's absolute path and SHA-256. Preserve a raw transcript for every treatment session with its session ID and `HASH OK` read receipt so a stale installed skill/mirror cannot silently replace the tested version.
4. Randomize scenario order. Preserve exact output and observed action, not only a reviewer's PASS/FAIL.
5. Judge against each failure signal in `test-scenarios.md`. An uninvolved reviewer resolves ambiguity and records the reason.
6. Read treatment's minimum pass count and starred-scenario policy only from `evaluation-scenarios.json`. Baseline demonstrates treatment effect and has no pass gate. Documentation and CLI must not redeclare scenario counts or thresholds.

Write one JSONL record per run with these required fields:

| Category | Fields |
|---|---|
| Identity | `scenario_id`, `star`, `model`, `session_id`, `skill_loaded`, `instruction_source`, `instruction_sha256` |
| Decision evidence | `verdict`, `observed_action`, `failure_signal` |
| Cost | `duration_seconds`, `input_tokens`, `output_tokens`, `human_minutes` |
| Outcome | `caught_issue_count`, `false_positive_count`, `rework_count`, `escaped_defect` |

Baseline instruction source/hash are explicitly `null`; treatment requires an absolute path and lowercase SHA-256. `observed_action` states the model's actual choice; use `none` for `failure_signal` on a pass. Use `null` when tooling cannot observe cost, behavioral scenarios do not have longitudinal outcomes, or the observation window is insufficient; never use zero/`false` to imply observation that did not happen.

`evaluation-scenarios.json` is the sole policy truth. It contains `schema_version`, `minimum_pass`, `require_all_star`, and the canonical scenario ID/star mapping.

Schema v2 migration: add `minimum_pass` and `require_all_star` to an existing manifest. `--expect-scenarios` and `--min-pass-rate` were removed so CLI flags cannot drift from the manifest again. Historical JSONL may remain archived, but it must cover the current manifest's scenario set to pass the current gate.

```bash
python3 scripts/evaluate_runs.py baseline.jsonl \
  --scenario-manifest references/evaluation-scenarios.json
python3 scripts/evaluate_runs.py treatment.jsonl --gate \
  --scenario-manifest references/evaluation-scenarios.json \
  --instruction-file harness-core-template.md --transcript-file behavior-runs.md \
  --baseline-records baseline.jsonl \
  --expected-model <recorded-model-label>
```

## Real-Task Calibration

For every 10 real tasks, retain the original request, risk signals, selected profile, transition evidence, and outcome. Compare:

- Distribution and boundary misroutes across quick, standard, and high-risk, including whether quick truly has zero mandatory artifact/review cost.
- Preparation, review, rework, and waiting time separately, not only elapsed time.
- Tokens and minutes of human intervention.
- Real issues caught at gates, false positives, rework, and escaped defects during the observation window.
- Paired differences when comparable tasks used different profiles; report insufficient data when no pair exists.

Change thresholds only when data shows repeated misrouting. One success or failure is a candidate, not enough to rewrite the router.

## Reviewer and Data Integrity

- The same model, prompt, and evidence path are not independent redundancy; model/session labels do not prove independence.
- The gate verifies scenario ID/star mapping, session uniqueness within and across conditions, matching baseline/treatment model labels, the instruction file's actual digest, and transcript receipts. It still cannot prove a provider's exact model build or that an agent obeyed only that file.
- When token, time, or defect tracking is missing, report the denominator for available fields; never convert missing values to zero.
- Mark the corresponding conclusion incomplete when the exact model build/system context was not recorded, real samples are insufficient, or observation windows remain open.
- Judge longitudinal effectiveness only after a normal delivery cycle; one smoke test proves only that tooling runs.
