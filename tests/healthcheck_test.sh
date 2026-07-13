#!/usr/bin/env bash
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/fables-healthcheck.XXXXXX")"
PASS=0
FAIL=0

cleanup() {
  rm -rf "$TMP"
}
trap cleanup EXIT

make_fixture() {
  local name="$1"
  local repo="$TMP/$name"
  mkdir -p "$repo"
  cp -R "$ROOT/." "$repo/"
  rm -rf "$repo/.git"
  printf '%s\n' "$repo"
}

replace_once() {
  local path="$1"
  local pattern="$2"
  local replacement="$3"
  python3 - "$path" "$pattern" "$replacement" <<'PY'
import pathlib
import re
import sys

path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
updated, count = re.subn(sys.argv[2], sys.argv[3], text, count=1, flags=re.M | re.S)
if count != 1:
    raise SystemExit(f"fixture mutation expected one match, got {count}: {path}")
path.write_text(updated, encoding="utf-8")
PY
}

ok() {
  PASS=$((PASS + 1))
  printf 'PASS: %s\n' "$1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  printf 'FAIL: %s\n' "$1"
}

expect_accept() {
  local name="$1"
  local repo="$2"
  local output
  if output=$(cd "$repo" && ./healthcheck.sh 2>&1); then
    ok "$name"
  else
    not_ok "${name}（應通過，實際輸出：${output}）"
  fi
}

expect_reject() {
  local name="$1"
  local repo="$2"
  local output
  if output=$(cd "$repo" && ./healthcheck.sh 2>&1); then
    not_ok "${name}（應阻擋，實際 exit 0：${output}）"
  else
    ok "$name"
  fi
}

baseline=$(make_fixture baseline)
expect_accept '完整 repository 通過' "$baseline"

bad_description=$(make_fixture bad-description)
replace_once "$bad_description/android/SKILL.md" \
  '^description:[^\n]*$' 'description: Full workflow summary with no trigger condition'
expect_reject 'description 不是 Use when 觸發條件時阻擋' "$bad_description"

missing_answer=$(make_fixture missing-answer)
replace_once "$missing_answer/android/references/test-scenarios.md" \
  '\*\*參考答案\*\*' '**答案**'
expect_reject '測驗題缺參考答案段落時阻擋' "$missing_answer"

too_few_questions=$(make_fixture too-few-questions)
replace_once "$too_few_questions/android/references/test-scenarios.md" \
  '\n### T5.*\Z' $'\n'
expect_reject 'domain 測驗少於五題時阻擋而非只警告' "$too_few_questions"

bad_manifest=$(make_fixture bad-manifest)
printf '%s\n' \
  '{' \
  '  "schema_version": 1,' \
  '  "scope": "cross-task high-risk rules",' \
  '  "rules": [' \
  '    {' \
  '      "id": "TEST-001",' \
  '      "status": "active",' \
  '      "source": {' \
  '        "path": "governance/rules/judgment.md",' \
  '        "marker": "MARKER-DOES-NOT-EXIST"' \
  '      },' \
  '      "tests": [' \
  '        {' \
  '          "path": "governance/OFFLINE-TESTSET.md",' \
  '          "marker": "T-demo-2"' \
  '        }' \
  '      ],' \
  '      "enforcement": {' \
  '        "level": "offline-test",' \
  '        "path": "governance/OFFLINE-TESTSET.md"' \
  '      }' \
  '    }' \
  '  ]' \
  '}' > "$bad_manifest/_meta/rules-manifest.json"
expect_reject 'manifest 的來源 marker 不存在時阻擋' "$bad_manifest"

validator_crash=$(make_fixture validator-crash)
printf '\377' > "$validator_crash/tests/invalid-utf8.txt"
printf '%s\n' \
  '{' \
  '  "schema_version": 1,' \
  '  "scope": "cross-task high-risk rules",' \
  '  "rules": [' \
  '    {' \
  '      "id": "TEST-001",' \
  '      "status": "hardened",' \
  '      "source": {' \
  '        "path": "governance/rules/judgment.md",' \
  '        "marker": "## 2. 何時算真的完成"' \
  '      },' \
  '      "tests": [' \
  '        {' \
  '          "path": "governance/OFFLINE-TESTSET.md",' \
  '          "marker": "T-demo-2"' \
  '        }' \
  '      ],' \
  '      "enforcement": {' \
  '        "level": "test",' \
  '        "path": "tests/invalid-utf8.txt",' \
  '        "marker": "unreadable"' \
  '      }' \
  '    }' \
  '  ]' \
  '}' > "$validator_crash/_meta/rules-manifest.json"
expect_reject 'manifest validator 非預期崩潰時仍阻擋' "$validator_crash"

missing_mirror=$(make_fixture missing-mirror)
rm "$missing_mirror/en/android/SKILL.md"
expect_reject '正典 skill 缺英文鏡像時阻擋' "$missing_mirror"

broken_harness_tool=$(make_fixture broken-harness-tool)
printf '%s\n' 'if broken syntax' >> "$broken_harness_tool/harness-writing/scripts/evaluate_runs.py"
expect_reject 'Harness Python tooling 語法錯誤時阻擋' "$broken_harness_tool"

project_harness=$(make_fixture project-harness)
mkdir -p "$project_harness/.claude/skills/harness/references"
printf '%s\n' \
  '---' \
  'name: harness' \
  'description: Use when changing this repository.' \
  '---' \
  '# Project Harness' > "$project_harness/.claude/skills/harness/SKILL.md"
printf '%s\n' '# Project Harness Pipelines' > "$project_harness/.claude/skills/harness/references/pipelines.md"
expect_accept 'project-local .claude Harness 不要求 collection 英文鏡像' "$project_harness"

bad_evaluation_scenarios=$(make_fixture bad-evaluation-scenarios)
replace_once "$bad_evaluation_scenarios/harness-writing/references/evaluation-scenarios.json" \
  '"id": "T1", "star": true' '"id": "T1", "star": false'
expect_reject 'evaluation scenario manifest 與 Markdown ★ mapping 漂移時阻擋' "$bad_evaluation_scenarios"

printf '%s\n' '────────────────────────────'
printf 'PASS=%s FAIL=%s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
