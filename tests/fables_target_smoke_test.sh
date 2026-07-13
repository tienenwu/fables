#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/fables-target-smoke.XXXXXX")"

cleanup() {
  rm -rf "$TMP"
}
trap cleanup EXIT

TARGET="$TMP/repo"
mkdir -p "$TARGET"
cp -R "$ROOT/." "$TARGET/"
rm -rf "$TARGET/.git"

python3 "$TARGET/harness-writing/scripts/render_harness.py" \
  --template "$TARGET/harness-writing/harness-core-template.md" \
  --config "$TARGET/docs/plans/2026-07-13-harness-v2-evidence-driven/fables-adapter-config.json" \
  --output "$TARGET"

if rg -n '\{\{[^}]+\}\}' "$TARGET/.claude/skills/harness" "$TARGET/docs/contracts"; then
  printf '%s\n' 'FAIL: rendered target contains unresolved slots' >&2
  exit 1
fi

if [ "${FABLES_SMOKE_CORRUPT:-0}" = "1" ]; then
  printf '%s\n' 'if broken syntax' >> "$TARGET/harness-writing/scripts/evaluate_runs.py"
fi

(
  cd "$TARGET"
  ./tests/harness_tooling_test.sh
  ./tests/healthcheck_test.sh
  ./healthcheck.sh
)

printf '%s\n' 'TARGET_ARTIFACT_SHA256'
shasum -a 256 \
  "$TARGET/.claude/skills/harness/SKILL.md" \
  "$TARGET/.claude/skills/harness/references/pipelines.md" \
  "$TARGET/docs/contracts/README.md"
printf '%s\n' 'FABLES_TARGET_SMOKE=PASS'
