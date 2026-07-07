#!/usr/bin/env bash
# skill collection 健檢 — 機器可判定的退化檢查。用法：./healthcheck.sh
# 退出碼：0=全過 1=有 FAIL。WARN 不擋，但要看。
set -uo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
PASS=0; WARN=0; FAIL=0
ok(){ PASS=$((PASS+1)); }
wa(){ WARN=$((WARN+1)); echo "⚠️  WARN: $1"; }
ng(){ FAIL=$((FAIL+1)); echo "❌ FAIL: $1"; }

SKILL_DIRS=$(find "$REPO" -maxdepth 2 -name SKILL.md | sed 's|/SKILL.md||')

## 1. 行數上限（style-contract 硬規則）
for d in $SKILL_DIRS; do
  n=$(wc -l < "$d/SKILL.md")
  [ "$n" -le 150 ] && ok || ng "$(basename $d)/SKILL.md 超上限（${n} > 150 行）"
  for r in "$d"/references/*.md; do
    [ -f "$r" ] || continue
    n=$(wc -l < "$r")
    [ "$n" -le 220 ] && ok || ng "$(basename $d)/references/$(basename $r) 超上限（${n} > 220 行）"
  done
done

## 2. frontmatter 完整性
for d in $SKILL_DIRS; do
  head -1 "$d/SKILL.md" | grep -q '^---$' && ok || ng "$(basename $d)/SKILL.md 缺 frontmatter"
  grep -q '^name:' "$d/SKILL.md" && grep -q '^description:' "$d/SKILL.md" && ok \
    || ng "$(basename $d)/SKILL.md frontmatter 缺 name/description"
done

## 3. 測驗集完整性（每 skill ≥5 題、≥2 ★；規則與測驗同進退）
for d in $SKILL_DIRS; do
  ts="$d/references/test-scenarios.md"
  if [ -f "$ts" ]; then
    t=$(grep -c '^### ' "$ts"); s=$(grep -c '★' "$ts")
    [ "$t" -ge 5 ] && [ "$s" -ge 2 ] && ok || wa "$(basename $d) 測驗集不足（${t}題/${s}★）"
  else
    case "$(basename $d)" in thinking-kernel|dispatching-subagents|harness-writing|feature-flow) ok ;; # 豁免：非 domain 型
      *) wa "$(basename $d) 缺 test-scenarios.md" ;;
    esac
  fi
done

## 5. 簡體字混入（逐字核對過的純簡體字集；跳過 en/ 翻譯目錄）
if command -v python3 >/dev/null; then
  hits=$(python3 - "$REPO" <<'EOF'
import pathlib,sys
# 注意：不含與日文新字體同形的字（画区学体写声図単…）——本生態系有日文內容
simp=set("传给发应该处让说这没过还动经权无组冲订阅删设记错误语请响铁类库线点节态样构问题为对时现执见证实压专业优别开关闭连队务书门长东车马鸟习买卖读认识议论谁调众当归难备变复条张陈岁诉网络软盘头颜图乐观风飞机场馆护顾虑愿诊断续继纪师围绕远进选择泽释紧骤")
n=0
for f in pathlib.Path(sys.argv[1]).rglob("*.md"):
    if ".git" in f.parts: continue
    if "en" in f.parts: continue   # 跳過英文翻譯目錄
    for i,l in enumerate(f.read_text(encoding="utf-8").splitlines(),1):
        bad=[c for c in l if c in simp]
        if bad: n+=1; print(f"{f}:{i}: {''.join(bad)}")
print(n)
EOF
)
  last=$(echo "$hits" | tail -1)
  [ "$last" = "0" ] && ok || { echo "$hits" | sed '$d'; ng "簡體字混入 ${last} 處"; }
fi

## 7. 時效標註過期（查證日期超過 6 個月 → 重驗）
now=$(( $(date +%Y) * 12 + $(date +%m | sed 's/^0//') ))
while IFS=: read -r f rest; do
  ym=$(echo "$rest" | grep -o '20[0-9][0-9]-[0-9][0-9]' | head -1); [ -n "$ym" ] || continue
  then_m=$(( ${ym%-*} * 12 + $(echo ${ym#*-} | sed 's/^0//') ))
  if [ $(( now - then_m )) -ge 6 ]; then wa "時效標註過期（${ym}）：$f — 該重驗選型"; else ok; fi
done < <(grep -rn '查證日期' "$REPO" --include='*.md' | grep -v '.git')

echo "────────────────────────────"
echo "PASS=${PASS} WARN=${WARN} FAIL=${FAIL}"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
