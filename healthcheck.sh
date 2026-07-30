#!/usr/bin/env bash
# skill collection 健檢 — 只宣稱檢查下列可機械判定的退化。用法：./healthcheck.sh [--check-deployed]
# --check-deployed：額外驗 repo 樣板 → ${FABLES_DEPLOY_ROOT:-~/.claude} 生效副本的章節級同步（只出 WARN）。
# 退出碼：0=無 FAIL；1=至少一個 FAIL。WARN 不阻擋。
set -uo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
PASS=0
WARN=0
FAIL=0

CHECK_DEPLOYED=0
DEPLOY_ROOT="${FABLES_DEPLOY_ROOT:-${HOME}/.claude}"
for arg in "$@"; do
  case "$arg" in
    --check-deployed) CHECK_DEPLOYED=1 ;;
    -h|--help) printf '用法：%s [--check-deployed]\n' "$0"; exit 0 ;;
    *) printf '未知參數：%s\n' "$arg"; exit 2 ;;
  esac
done

ok() { PASS=$((PASS + 1)); }
wa() { WARN=$((WARN + 1)); printf '⚠️  WARN: %s\n' "$1"; }
ng() { FAIL=$((FAIL + 1)); printf '❌ FAIL: %s\n' "$1"; }
record_validator_failure() {
  local label="$1"
  local output="$2"
  if [ -z "$output" ]; then
    ng "$label 執行失敗且沒有診斷輸出"
    return
  fi
  while IFS= read -r line; do [ -n "$line" ] && ng "${label}：$line"; done <<< "$output"
}
record_validator_warning() {
  local label="$1"
  local output="$2"
  if [ -z "$output" ]; then
    wa "${label} 執行失敗且沒有診斷輸出"
    return
  fi
  while IFS= read -r line; do [ -n "$line" ] && wa "${label}：$line"; done <<< "$output"
}

## 1. 行數上限
while IFS= read -r skill; do
  d="${skill%/SKILL.md}"
  n=$(wc -l < "$skill")
  if [ "$n" -le 150 ]; then ok; else ng "${skill#"$REPO"/} 超上限（${n} > 150 行）"; fi
  for reference in "$d"/references/*.md; do
    [ -f "$reference" ] || continue
    n=$(wc -l < "$reference")
    if [ "$n" -le 220 ]; then ok; else ng "${reference#"$REPO"/} 超上限（${n} > 220 行）"; fi
  done
done < <(find "$REPO" -path "$REPO/.git" -prune -o -type f -name SKILL.md -print | sort)

## 2. frontmatter 與觸發 description
while IFS= read -r skill; do
  rel="${skill#"$REPO"/}"
  if ! head -1 "$skill" | grep -q '^---$'; then
    ng "$rel 缺 frontmatter"
    continue
  fi

  fields=$(sed -n '2,/^---$/p' "$skill" | sed '$d' | sed -n 's/^\([A-Za-z][A-Za-z0-9_-]*\):.*/\1/p')
  if [ "$fields" != $'name\ndescription' ]; then
    ng "$rel frontmatter 只能依序包含 name 與 description"
  else
    ok
  fi

  name=$(sed -n 's/^name:[[:space:]]*//p' "$skill" | head -1)
  if [[ "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then ok; else ng "$rel name 不是 kebab-case"; fi

  if grep -q '^description: Use when' "$skill"; then
    ok
  else
    ng "$rel description 必須以 Use when 開頭，且只描述觸發條件"
  fi

  description=$(sed -n 's/^description:[[:space:]]*//p' "$skill" | head -1)
  chars=$(printf '%s' "$description" | wc -m | tr -d ' ')
  if [ "$chars" -le 500 ]; then ok; else ng "$rel description 超過 500 字元"; fi
done < <(find "$REPO" -path "$REPO/.git" -prune -o -type f -name SKILL.md -print | sort)

## 3. domain SKILL 必要章節
while IFS= read -r skill; do
  d="${skill%/SKILL.md}"
  base=$(basename "$d")
  ts="$d/references/test-scenarios.md"
  case "$base" in
    thinking-kernel|dispatching-subagents|harness-writing|feature-flow) continue ;;
  esac
  if [ ! -f "$ts" ]; then
    ng "$base 缺 references/test-scenarios.md"
    continue
  fi
  missing=""
  for heading in '核心原則' '開工分流' '紅線' '失敗訊號' 'references 索引'; do
    grep -q "^## .*${heading}" "$skill" || missing="${missing}${heading}, "
  done
  if [ -z "$missing" ]; then ok; else ng "$base/SKILL.md 缺必要章節：${missing%, }"; fi
done < <(find "$REPO" -mindepth 2 -maxdepth 2 -type f -name SKILL.md -print | sort)

## 4. 測驗集結構與題數
if command -v python3 >/dev/null; then
  scenario_output=$(python3 - "$REPO" 2>&1 <<'PY'
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
errors = []
for path in sorted(root.glob("*/references/test-scenarios.md")):
    text = path.read_text(encoding="utf-8")
    blocks = [b for b in re.split(r"(?=^### )", text, flags=re.M) if b.startswith("### ")]
    stars = sum("★" in block.splitlines()[0] for block in blocks)
    if len(blocks) < 5 or stars < 2:
        errors.append(f"{path.relative_to(root)} 測驗集不足（{len(blocks)}題/{stars}★）")
    for index, block in enumerate(blocks, 1):
        header = block.splitlines()[0]
        missing = [label for label in ("**情境**：", "**參考答案**：", "**不通過訊號**：") if label not in block]
        if "來源：" not in header:
            missing.append("標題來源")
        if missing:
            errors.append(f"{path.relative_to(root)} 第{index}題缺：{', '.join(missing)}")

harness_tests = root / "harness-writing/references/test-scenarios.md"
harness_manifest = root / "harness-writing/references/evaluation-scenarios.json"
try:
    rubric = {}
    for header in re.findall(r"^###\s+(★?)(T[0-9]+)\.", harness_tests.read_text(encoding="utf-8"), flags=re.M):
        star, scenario_id = header
        rubric[scenario_id] = bool(star)
    manifest_data = json.loads(harness_manifest.read_text(encoding="utf-8"))
    manifest_items = manifest_data.get("scenarios", []) if isinstance(manifest_data, dict) else []
    manifest_ids = [
        item.get("id")
        for item in manifest_items
        if isinstance(item, dict)
    ]
    manifest_mapping = {
        item.get("id"): item.get("star")
        for item in manifest_items
        if isinstance(item, dict)
    }
    if manifest_data.get("schema_version") != 2:
        errors.append("harness evaluation scenario manifest schema_version 必須是 2")
    minimum_pass = manifest_data.get("minimum_pass")
    if (
        not isinstance(minimum_pass, int)
        or isinstance(minimum_pass, bool)
        or not 1 <= minimum_pass <= len(manifest_mapping)
    ):
        errors.append("harness evaluation scenario manifest minimum_pass 必須介於 1 與題數之間")
    if not isinstance(manifest_data.get("require_all_star"), bool):
        errors.append("harness evaluation scenario manifest require_all_star 必須是 boolean")
    if len(manifest_ids) != len(set(manifest_ids)):
        errors.append("harness evaluation scenario manifest ID 不得重複")
    if manifest_mapping != rubric:
        errors.append("harness evaluation scenario manifest 與 test-scenarios ID/★ mapping 不一致")
except Exception as exc:
    errors.append(f"harness evaluation scenario manifest 無法驗證：{exc}")
if errors:
    print("\n".join(errors))
    raise SystemExit(1)
PY
  )
  scenario_status=$?
  if [ "$scenario_status" -eq 0 ]; then
    ok
  else
    record_validator_failure "測驗集 validator" "$scenario_output"
  fi
else
  ng "找不到 python3，無法驗證測驗格式與規則 manifest"
fi

## 5. 跨任務高風險規則 manifest
if command -v python3 >/dev/null; then
  manifest_output=$(python3 - "$REPO" 2>&1 <<'PY'
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
manifest = root / "_meta/rules-manifest.json"
errors = []
try:
    data = json.loads(manifest.read_text(encoding="utf-8"))
except Exception as exc:
    print(f"_meta/rules-manifest.json 無法解析：{exc}")
    raise SystemExit(1)

if data.get("schema_version") != 1:
    errors.append("rules-manifest schema_version 必須是 1")
rules = data.get("rules")
if not isinstance(rules, list) or not rules:
    errors.append("rules-manifest rules 必須是非空陣列")
    rules = []

ids = set()
allowed_status = {"candidate", "active", "hardened", "deprecated"}
allowed_levels = {"documentation", "offline-test", "lint", "ci", "hook", "test", "schema"}

def check_location(rule_id, label, location):
    if not isinstance(location, dict):
        errors.append(f"{rule_id} {label} 必須是物件")
        return
    rel = location.get("path")
    marker = location.get("marker")
    if not isinstance(rel, str) or not rel:
        errors.append(f"{rule_id} {label}.path 缺失")
        return
    path = root / rel
    if not path.is_file():
        errors.append(f"{rule_id} {label} 路徑不存在：{rel}")
        return
    if marker and marker not in path.read_text(encoding="utf-8"):
        errors.append(f"{rule_id} {label} marker 不存在：{rel} → {marker}")

for rule in rules:
    rule_id = rule.get("id", "<missing-id>") if isinstance(rule, dict) else "<invalid-rule>"
    if not re.fullmatch(r"[A-Z][A-Z0-9]+-[0-9]{3}", rule_id):
        errors.append(f"規則 ID 格式錯誤：{rule_id}")
    elif rule_id in ids:
        errors.append(f"規則 ID 重複：{rule_id}")
    ids.add(rule_id)
    if not isinstance(rule, dict):
        continue
    status = rule.get("status")
    if status not in allowed_status:
        errors.append(f"{rule_id} status 不合法：{status}")
    check_location(rule_id, "source", rule.get("source"))
    tests = rule.get("tests")
    if status in {"active", "hardened"} and (not isinstance(tests, list) or not tests):
        errors.append(f"{rule_id} active/hardened 規則至少需要一個 test")
    for index, test in enumerate(tests or [], 1):
        check_location(rule_id, f"tests[{index}]", test)
    enforcement = rule.get("enforcement")
    if not isinstance(enforcement, dict) or enforcement.get("level") not in allowed_levels:
        errors.append(f"{rule_id} enforcement.level 不合法")
    else:
        check_location(rule_id, "enforcement", enforcement)
        if status == "hardened" and enforcement.get("level") in {"documentation", "offline-test"}:
            errors.append(f"{rule_id} hardened 規則必須由 lint/ci/hook/test/schema 強制")

if errors:
    print("\n".join(errors))
    raise SystemExit(1)
PY
  )
  manifest_status=$?
  if [ "$manifest_status" -eq 0 ]; then
    ok
  else
    record_validator_failure "規則 manifest validator" "$manifest_output"
  fi
fi

## 6. Harness Python tooling 語法
if command -v python3 >/dev/null; then
  tooling_output=$(python3 - "$REPO" 2>&1 <<'PY'
import ast
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
paths = sorted((root / "harness-writing/scripts").glob("*.py"))
errors = []
if not paths:
    errors.append("harness-writing/scripts 缺少 Python tooling")
for path in paths:
    try:
        ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
    except (OSError, UnicodeError, SyntaxError) as exc:
        errors.append(f"{path.relative_to(root)} 無法解析：{exc}")
if errors:
    print("\n".join(errors))
    raise SystemExit(1)
PY
  )
  tooling_status=$?
  if [ "$tooling_status" -eq 0 ]; then
    ok
  else
    record_validator_failure "Harness tooling validator" "$tooling_output"
  fi
fi

## 7. 正典與英文鏡像路徑一致性
while IFS= read -r canonical; do
  rel="${canonical#"$REPO"/}"
  case "$rel" in
    README.md|README.zh-TW.md|docs/*|.claude/*) continue ;;
  esac
  if [ -f "$REPO/en/$rel" ]; then ok; else ng "$rel 缺英文鏡像 en/$rel"; fi
done < <(find "$REPO" -path "$REPO/en" -prune -o -path "$REPO/.git" -prune -o -type f -name '*.md' -print | sort)

## 8. 簡體字混入（跳過 en/ 英文鏡像）
if command -v python3 >/dev/null; then
  hits=$(python3 - "$REPO" <<'PY'
import pathlib
import sys

simp = set("传给发应该处让说这没过还动经权无组冲订阅删设记错误语请响铁类库线点节态样构问题为对时现执见证实压专业优别开关闭连队务书门长东车马鸟习买卖读认识议论谁调众当归难备变复条张陈岁诉网络软盘头颜图乐观风飞机场馆护顾虑愿诊断续继纪师围绕远进选择泽释紧骤")
root = pathlib.Path(sys.argv[1])
count = 0
for path in root.rglob("*.md"):
    if ".git" in path.parts or "en" in path.parts:
        continue
    for line_no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        bad = [char for char in line if char in simp]
        if bad:
            count += 1
            print(f"{path}:{line_no}: {''.join(bad)}")
print(count)
PY
  )
  last=$(printf '%s\n' "$hits" | tail -1)
  if [ "$last" = "0" ]; then
    ok
  else
    printf '%s\n' "$hits" | sed '$d'
    ng "簡體字混入 ${last} 處"
  fi
fi

## 9. 時效標註過期（查證日期超過 6 個月只警告）
now=$(( $(date +%Y) * 12 + $(date +%m | sed 's/^0//') ))
while IFS=: read -r file rest; do
  ym=$(printf '%s' "$rest" | grep -o '20[0-9][0-9]-[0-9][0-9]' | head -1)
  [ -n "$ym" ] || continue
  then_m=$(( ${ym%-*} * 12 + $(printf '%s' "${ym#*-}" | sed 's/^0//') ))
  if [ $(( now - then_m )) -ge 6 ]; then
    wa "時效標註過期（${ym}）：${file#"$REPO"/} — 該重驗選型"
  else
    ok
  fi
done < <(grep -rn '查證日期' "$REPO" --include='*.md' --exclude-dir='.git' --exclude-dir='en')

## 10. 部署漂移（opt-in --check-deployed；repo 樣板 → 生效副本的章節級同步，只出 WARN）
# 只驗「樣板有、生效缺」的章節與 agent 檔；生效副本本來就會多出個人內容
# （教訓記錄實例、個人 agent、環境特定措辭），那不是漂移，逐檔 diff 會永遠告警。
if [ "$CHECK_DEPLOYED" -eq 1 ]; then
  if [ ! -d "$DEPLOY_ROOT" ]; then
    wa "找不到生效目錄 ${DEPLOY_ROOT} — 跳過部署檢查"
  elif ! command -v python3 >/dev/null; then
    wa "找不到 python3 — 跳過部署檢查"
  else
    deployed_output=$(python3 - "$REPO" "$DEPLOY_ROOT" 2>&1 <<'PY'
import pathlib
import re
import sys

repo = pathlib.Path(sys.argv[1])
home = pathlib.Path(sys.argv[2])
warnings = []

def stems(path):
    """回傳 ## 章節標題主幹：去括號補述、剝前導編號。檔案不存在回 None。

    剝編號是因為生效副本可以合法插入自己的章節（例：golden-examples 多一節
    「UI 視覺方向」），那會讓後面每一節的編號位移，逐字比對會全部誤報。
    """
    if not path.is_file():
        return None
    text = path.read_text(encoding="utf-8")
    out = []
    for match in re.finditer(r"^##\s+(.+)$", text, flags=re.M):
        title = re.split(r"[（(]", match.group(1))[0].strip()
        title = re.sub(r"^[0-9]+\s*[.、]\s*", "", title).strip()
        if title:
            out.append(title)
    return out

PAIRS = [
    ("governance/rules/judgment.md", "rules/judgment.md"),
    ("governance/rules-ondemand/maintenance.md", "rules-ondemand/maintenance.md"),
    ("governance/skills/golden-examples/SKILL.md", "skills/golden-examples/SKILL.md"),
    ("governance/CLAUDE.md.template", "CLAUDE.md"),
]
for src_rel, dst_rel in PAIRS:
    src = stems(repo / src_rel)
    if src is None:
        warnings.append(f"樣板不存在：{src_rel}")
        continue
    dst = stems(home / dst_rel)
    if dst is None:
        warnings.append(f"生效副本缺檔：{dst_rel}（樣板 {src_rel}）")
        continue
    # 雙向子字串比對：容忍生效端把節名寫得更具體（「UI 文案」→「日文 UI 文案」）。
    # 代價是措辭大改的同名節仍算「有」——本檢查只宣稱章節級存在性，不驗內文同步。
    missing = [s for s in src if not any(s in d or d in s for d in dst)]
    if missing:
        warnings.append(f"{dst_rel} 缺樣板章節「{'」「'.join(missing)}」（樣板 {src_rel} 已更新，未同步）")

src_agents = {p.name for p in sorted((repo / "governance/agents").glob("*.md"))}
dst_dir = home / "agents"
if not src_agents:
    warnings.append("樣板 governance/agents/ 沒有任何 agent 定義")
elif not dst_dir.is_dir():
    warnings.append("生效副本缺目錄：agents/")
else:
    missing_agents = sorted(src_agents - {p.name for p in dst_dir.glob("*.md")})
    if missing_agents:
        warnings.append(f"agents/ 缺樣板 agent：{', '.join(missing_agents)}")

if warnings:
    print("\n".join(warnings))
    raise SystemExit(1)
PY
    )
    deployed_status=$?
    if [ "$deployed_status" -eq 0 ]; then
      ok
    else
      record_validator_warning "部署同步" "$deployed_output"
    fi
  fi
fi

printf '%s\n' '────────────────────────────'
printf 'PASS=%s WARN=%s FAIL=%s\n' "$PASS" "$WARN" "$FAIL"
[ "$FAIL" -eq 0 ]
