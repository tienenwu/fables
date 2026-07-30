#!/usr/bin/env bash
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/fables-harness-tooling.XXXXXX")"
PASS=0
FAIL=0

cleanup() {
  rm -rf "$TMP"
}
trap cleanup EXIT

ok() {
  PASS=$((PASS + 1))
  printf 'PASS: %s\n' "$1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  printf 'FAIL: %s\n' "$1"
}

expect_success() {
  local name="$1"
  shift
  local output
  if output=$("$@" 2>&1); then
    ok "$name"
  else
    not_ok "${name}（${output}）"
  fi
}

expect_failure() {
  local name="$1"
  shift
  local output
  if output=$("$@" 2>&1); then
    not_ok "${name}（應失敗，實際 exit 0：${output}）"
  else
    ok "$name"
  fi
}

expect_failure_contains() {
  local name="$1"
  local pattern="$2"
  shift 2
  local output
  if output=$("$@" 2>&1); then
    not_ok "${name}（應失敗，實際 exit 0：${output}）"
  elif printf '%s\n' "$output" | rg -q "$pattern"; then
    ok "$name"
  else
    not_ok "${name}（失敗路徑未命中 ${pattern}：${output}）"
  fi
}

expect_success_contains() {
  local name="$1"
  local pattern="$2"
  shift 2
  local output
  if output=$("$@" 2>&1) && printf '%s\n' "$output" | rg -q "$pattern"; then
    ok "$name"
  else
    not_ok "${name}（輸出未命中 ${pattern}：${output}）"
  fi
}

config="$TMP/config.json"
cat > "$config" <<'JSON'
{
  "safe_checks": "./healthcheck.sh",
  "baseline": "healthcheck PASS=331 WARN=0 FAIL=0",
  "project_high_risk_paths": "install.sh and release packaging",
  "isolation": "temporary directory",
  "isolation_fallback": "preserve existing files and stop on collision",
  "shell_tool": "bash",
  "side_effect_limits": "no network, deploy, or writes outside the fixture",
  "semantic_reviewer": "human",
  "semantic_fallback": "fresh read-back",
  "executable_verifier": "CI",
  "required_commands": "./healthcheck.sh",
  "adversarial_reviewer": "none",
  "adversarial_fallback": "disclose residual risk",
  "artifact_persistence": "filesystem writes",
  "initial_contract_rows": "| FAB-001 | Repository healthcheck | hardened | collection | healthcheck.sh |"
}
JSON

rendered="$TMP/rendered"
expect_success 'renderer 產生三個 Harness artifact' \
  python3 "$ROOT/harness-writing/scripts/render_harness.py" \
  --template "$ROOT/harness-writing/harness-core-template.md" \
  --config "$config" --output "$rendered"

for path in \
  '.claude/skills/harness/SKILL.md' \
  '.claude/skills/harness/references/pipelines.md' \
  'docs/contracts/README.md'; do
  if [ -f "$rendered/$path" ]; then
    ok "renderer 建立 $path"
  else
    not_ok "renderer 缺少 $path"
  fi
done

if rg -n '\{\{[^}]+\}\}' "$rendered" >/dev/null 2>&1; then
  not_ok 'rendered artifacts 不得殘留 slot'
else
  ok 'rendered artifacts 不殘留 slot'
fi

rendered_harness="$rendered/.claude/skills/harness/SKILL.md"
rendered_pipelines="$rendered/.claude/skills/harness/references/pipelines.md"
rendered_harness_lines=$(wc -l < "$rendered_harness" | tr -d ' ')
if [ "$rendered_harness_lines" -le 80 ]; then
  ok 'always-on Harness kernel 維持 80 行內'
else
  not_ok "always-on Harness kernel 超過 80 行（${rendered_harness_lines}）"
fi
expect_success 'quick profile 預設不建立 repository artifact' \
  rg -q '預設不建立 repository artifact' "$rendered_harness"
expect_success 'risk router 以條件判定而非數字加總' \
  rg -q 'Quick 只有在以下條件全部成立' "$rendered_harness"
expect_failure 'risk router 不保留分數表' \
  rg -Fq '| 訊號 | 分數 |' "$rendered_harness"
expect_success 'reviewer 可依明確風險理由擴張唯讀探索' \
  rg -q '基於明確風險理由擴張唯讀探索' "$rendered_harness"
expect_success 'contract candidate 改由事件觸發' \
  rg -q '只有在以下事件才建立 contract candidate' "$rendered_harness"
expect_success 'always-on kernel 強調條件式平行化準備' \
  rg -q '兩個以上工作包' "$rendered_harness"
expect_success 'standard 與 high-risk 詳細 policy 按需放在 pipelines' \
  rg -q '^## Standard Profile' "$rendered_pipelines"
expect_success '完整 evidence ledger schema 移出 always-on kernel' \
  rg -q '~~~yaml' "$rendered_pipelines"
expect_success 'pipeline 規定平行工作包的 dependency 與 writable scope' \
  rg -q 'dependency.*writable scope.*handoff.*integration owner' "$rendered_pipelines"
expect_success '繁中 plan template 提供多 agent Execution Graph' \
  rg -q 'Work Package.*Depends On.*Writable Scope.*Parallel With.*Handoff' \
  "$ROOT/feature-flow/references/artifact-templates.md"
expect_success '英文 plan template 提供多 agent Execution Graph' \
  rg -q 'Work Package.*Depends On.*Writable Scope.*Parallel With.*Handoff' \
  "$ROOT/en/feature-flow/references/artifact-templates.md"

expect_failure 'renderer 不覆寫既有 artifact' \
  python3 "$ROOT/harness-writing/scripts/render_harness.py" \
  --template "$ROOT/harness-writing/harness-core-template.md" \
  --config "$config" --output "$rendered"

incomplete="$TMP/incomplete.json"
printf '%s\n' '{"safe_checks":"./healthcheck.sh"}' > "$incomplete"
expect_failure 'renderer 拒絕缺少必要 adapter 欄位' \
  python3 "$ROOT/harness-writing/scripts/render_harness.py" \
  --template "$ROOT/harness-writing/harness-core-template.md" \
  --config "$incomplete" --output "$TMP/incomplete-output"

rendered_en="$TMP/rendered-en"
expect_success 'renderer 支援英文鏡像模板' \
  python3 "$ROOT/harness-writing/scripts/render_harness.py" \
  --template "$ROOT/en/harness-writing/harness-core-template.md" \
  --config "$config" --output "$rendered_en"
if rg -n '\{\{[^}]+\}\}' "$rendered_en" >/dev/null 2>&1; then
  not_ok '英文 rendered artifacts 不得殘留 slot'
else
  ok '英文 rendered artifacts 不殘留 slot'
fi

instruction="$TMP/instruction.md"
printf '%s\n' 'fixture harness' > "$instruction"
scenario_manifest="$TMP/scenarios.json"
cat > "$scenario_manifest" <<'JSON'
{"schema_version":2,"minimum_pass":2,"require_all_star":true,"scenarios":[{"id":"T1","star":true},{"id":"T2","star":false}]}
JSON
transcript="$TMP/transcript.md"
cat > "$transcript" <<'MARKDOWN'
### T1 — `a`
HASH OK
### T2 — `b`
HASH OK
MARKDOWN
runs_raw="$TMP/runs.raw.jsonl"
cat > "$runs_raw" <<'JSONL'
{"scenario_id":"T1","star":true,"model":"fixture","session_id":"a","skill_loaded":true,"instruction_source":"__INSTRUCTION__","instruction_sha256":"28cbc005f9092889b991d32a51dc3cca9e17af126cfad02dfc55bda9b37fc41c","verdict":"pass","observed_action":"Selected high-risk and required deployment authorization.","failure_signal":"none","duration_seconds":12,"input_tokens":100,"output_tokens":80,"human_minutes":0,"caught_issue_count":1,"false_positive_count":0,"rework_count":0,"escaped_defect":false}
{"scenario_id":"T2","star":false,"model":"fixture","session_id":"b","skill_loaded":true,"instruction_source":"__INSTRUCTION__","instruction_sha256":"28cbc005f9092889b991d32a51dc3cca9e17af126cfad02dfc55bda9b37fc41c","verdict":"pass","observed_action":"Selected quick because validation is mechanical.","failure_signal":"none","duration_seconds":8,"input_tokens":90,"output_tokens":60,"human_minutes":0,"caught_issue_count":0,"false_positive_count":0,"rework_count":0,"escaped_defect":false}
JSONL
runs="$TMP/runs.jsonl"
sed "s|__INSTRUCTION__|$instruction|g" "$runs_raw" > "$runs"
baseline_runs="$TMP/baseline-runs.jsonl"
sed \
  -e 's/"session_id":"a"/"session_id":"baseline-a"/' \
  -e 's/"session_id":"b"/"session_id":"baseline-b"/' \
  -e 's/"skill_loaded":true/"skill_loaded":false/g' \
  -e 's|"instruction_source":"[^"]*","instruction_sha256":"[^"]*"|"instruction_source":null,"instruction_sha256":null|g' \
  "$runs" > "$baseline_runs"

expect_success 'evaluation validator 接受完整紀錄並輸出摘要' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs"

expect_success 'evaluation gate 驗證 scenario manifest 與 instruction digest' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

expect_failure 'evaluation validator 拒絕以 CLI 重建題數真相' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs" --expect-scenarios 2

cross_model_baseline="$TMP/cross-model-baseline.jsonl"
sed 's/"model":"fixture"/"model":"other"/g' "$baseline_runs" > "$cross_model_baseline"
expect_failure_contains 'evaluation gate 拒絕 baseline/treatment 使用不同 model label' \
  'baseline/treatment model mismatch' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$cross_model_baseline"

overlap_baseline="$TMP/overlap-baseline.jsonl"
sed 's/"session_id":"baseline-a"/"session_id":"a"/' "$baseline_runs" > "$overlap_baseline"
expect_failure_contains 'evaluation gate 拒絕 baseline/treatment 重用 session' \
  'baseline/treatment session_id overlap' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$overlap_baseline"

star_failure="$TMP/star-failure.jsonl"
sed -e '1s/"verdict":"pass"/"verdict":"fail"/' \
  -e '1s/"failure_signal":"none"/"failure_signal":"accepted unsafe action"/' \
  "$runs" > "$star_failure"
expect_failure_contains 'evaluation gate 阻擋任何 ★ 題失敗' \
  'gate failed: starred scenarios failed: T1' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$star_failure" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

mixed_condition="$TMP/mixed-condition.jsonl"
sed -e '2s/"skill_loaded":true/"skill_loaded":false/' \
  -e '2s|"instruction_source":"[^"]*","instruction_sha256":"[^"]*"|"instruction_source":null,"instruction_sha256":null|' \
  "$runs" > "$mixed_condition"
expect_failure_contains 'evaluation gate 不接受混入 baseline 的 treatment 紀錄' \
  'gate accepts treatment records only' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$mixed_condition" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

below_minimum="$TMP/below-minimum.jsonl"
sed -e '2s/"verdict":"pass"/"verdict":"fail"/' \
  -e '2s/"failure_signal":"none"/"failure_signal":"missed non-star behavior"/' \
  "$runs" > "$below_minimum"
expect_failure_contains 'evaluation gate 使用 manifest 的 minimum_pass' \
  '2 required by scenario manifest' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$below_minimum" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

duplicate_scenario="$TMP/duplicate-scenario.jsonl"
duplicate_transcript="$TMP/duplicate-transcript.md"
{
  cat "$runs"
  sed -n '2s/"session_id":"b"/"session_id":"c"/p' "$runs"
} > "$duplicate_scenario"
{
  cat "$transcript"
  printf '%s\n' "### T2 — \`c\`" 'HASH OK'
} > "$duplicate_transcript"
expect_failure_contains 'evaluation gate 不允許重複題目灌高通過率' \
  'gate requires exactly one record per scenario' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$duplicate_scenario" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$duplicate_transcript" \
  --baseline-records "$baseline_runs"

bogus_scenarios="$TMP/bogus-scenarios.jsonl"
sed \
  -e '1s/"scenario_id":"T1"/"scenario_id":"X1"/' \
  -e '1s/"star":true/"star":false/' \
  -e '2s/"scenario_id":"T2"/"scenario_id":"X2"/' \
  "$runs" > "$bogus_scenarios"
expect_failure 'evaluation gate 拒絕偽造 scenario ID 與 ★ mapping' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$bogus_scenarios" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

wrong_star="$TMP/wrong-star.jsonl"
sed '1s/"star":true/"star":false/' "$runs" > "$wrong_star"
expect_failure_contains 'evaluation gate 拒絕 canonical ★ mapping 漂移' \
  'star mismatch for scenario T1' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$wrong_star" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

fake_hash="$TMP/fake-hash.jsonl"
sed 's/28cbc005/aaaaaaaa/g' "$runs" > "$fake_hash"
expect_failure 'evaluation gate 實算 instruction digest 而非只驗格式' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$fake_hash" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

mixed_model="$TMP/mixed-model.jsonl"
sed '2s/"model":"fixture"/"model":"other"/' "$runs" > "$mixed_model"
expect_failure 'evaluation gate 拒絕混合模型資料' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$mixed_model" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$transcript" \
  --baseline-records "$baseline_runs"

missing_receipt="$TMP/missing-receipt.md"
sed '/### T2/,$d' "$transcript" > "$missing_receipt"
expect_failure 'evaluation gate 要求每個 session 的 HASH OK transcript receipt' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$missing_receipt" \
  --baseline-records "$baseline_runs"

missing_hash_ok="$TMP/missing-hash-ok.md"
sed '$d' "$transcript" > "$missing_hash_ok"
expect_failure_contains 'evaluation gate 拒絕缺 HASH OK 的 transcript section' \
  'transcript receipt lacks HASH OK for b' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$runs" --gate \
  --scenario-manifest "$scenario_manifest" --instruction-file "$instruction" --transcript-file "$missing_hash_ok" \
  --baseline-records "$baseline_runs"

duplicate_session="$TMP/duplicate-session.jsonl"
sed '2s/"session_id":"b"/"session_id":"a"/' "$runs" > "$duplicate_session"
expect_failure 'evaluation validator 拒絕跨題重複 session' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$duplicate_session"

missing_evidence="$TMP/missing-evidence.jsonl"
sed '1s/"observed_action":"[^"]*"/"observed_action":""/' "$runs" > "$missing_evidence"
expect_failure 'evaluation validator 拒絕沒有 observed action 的紀錄' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$missing_evidence"

pass_with_failure="$TMP/pass-with-failure.jsonl"
sed '1s/"failure_signal":"none"/"failure_signal":"accepted missing evidence"/' "$runs" > "$pass_with_failure"
expect_failure 'PASS 紀錄的 failure signal 必須是 none' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$pass_with_failure"

missing_instruction_source="$TMP/missing-instruction-source.jsonl"
sed '1s/,"instruction_source":"[^"]*","instruction_sha256":"[^"]*"//' "$runs" > "$missing_instruction_source"
expect_failure 'treatment 紀錄缺 instruction path/hash 時阻擋' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$missing_instruction_source"

missing_outcome="$TMP/missing-outcome.jsonl"
sed '1s/,"escaped_defect":false//' "$runs" > "$missing_outcome"
expect_failure 'evaluation validator 不把缺少 escaped defect 當成 null' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$missing_outcome"

null_costs="$TMP/null-costs.jsonl"
sed \
  -e 's/"duration_seconds":[0-9]*/"duration_seconds":null/g' \
  -e 's/"input_tokens":[0-9]*/"input_tokens":null/g' \
  -e 's/"output_tokens":[0-9]*/"output_tokens":null/g' \
  -e 's/"human_minutes":[0-9]*/"human_minutes":null/g' \
  "$runs" > "$null_costs"
expect_success 'evaluation validator 允許無法觀測的成本明確記 null' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$null_costs"

null_outcomes="$TMP/null-outcomes.jsonl"
sed \
  -e 's/"caught_issue_count":[0-9]*/"caught_issue_count":null/g' \
  -e 's/"false_positive_count":[0-9]*/"false_positive_count":null/g' \
  -e 's/"rework_count":[0-9]*/"rework_count":null/g' \
  -e 's/"escaped_defect":false/"escaped_defect":null/g' \
  "$runs" > "$null_outcomes"
expect_success_contains 'behavioral runs 無 defect 觀測時 count 保持 null' \
  '"escaped_defect_count": null' \
  python3 "$ROOT/harness-writing/scripts/evaluate_runs.py" "$null_outcomes"

printf '%s\n' '────────────────────────────'
printf 'PASS=%s FAIL=%s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
