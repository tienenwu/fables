#!/usr/bin/env bash
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

if "$ROOT/tests/fables_target_smoke_test.sh" >/dev/null 2>&1; then
  PASS=$((PASS + 1))
  printf '%s\n' 'PASS: fables target copy render + checks'
else
  FAIL=$((FAIL + 1))
  printf '%s\n' 'FAIL: fables target copy should pass'
fi

if FABLES_SMOKE_CORRUPT=1 "$ROOT/tests/fables_target_smoke_test.sh" >/dev/null 2>&1; then
  FAIL=$((FAIL + 1))
  printf '%s\n' 'FAIL: corrupted target should fail closed'
else
  PASS=$((PASS + 1))
  printf '%s\n' 'PASS: corrupted target fails closed'
fi

printf '%s\n' '────────────────────────────'
printf 'PASS=%s FAIL=%s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
