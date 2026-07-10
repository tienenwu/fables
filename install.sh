#!/usr/bin/env bash
# fables installer — installs the skill collection into Claude Code and/or Codex.
# No sudo, no network. Idempotent. Works on macOS /bin/bash 3.2 and Linux bash.
#
# bash-3.2 pitfall: ALWAYS brace a variable that is followed by CJK/full-width
# text — `$name統計` parses `name統計` as one identifier, `${name}統計` does not.
# Every interpolation in this script uses ${...} braces for exactly this reason.
set -euo pipefail

REPO="$(cd "$(dirname "${0}")" && pwd)"
CLAUDE_BASE="${HOME}/.claude/skills"
CODEX_BASE="${HOME}/.agents/skills"

# folder:installed-name pairs (bash 3.2 has no associative arrays, so use text).
MAPPINGS="
android:android-dev-playbook
ios:ios-dev-playbook
flutter:flutter-dev-playbook
frontend-web:frontend-web-playbook
backend-server:backend-server-playbook
go-concurrency:go-concurrency-playbook
rag:rag-playbook
mobile-ui:mobile-ui-playbook
thinking-kernel:thinking-kernel
dispatching-subagents:dispatching-subagents
agent-design:agent-design
harness-writing:harness-writing
feature-flow:feature-flow
"

LANG_MODE="zh"       # zh = canonical (default); en = overlay en/ mirror where present
TARGET="both"        # claude | codex | both
UNINSTALL="false"
DRY_RUN="false"

usage() {
  cat <<EOF
Usage: ./install.sh [--lang zh|en] [--target claude|codex|both] [--uninstall] [--dry-run]

  --lang zh        Install canonical Traditional Chinese content (default)
  --lang en        Overlay the en/ English mirror where it exists (falls back to zh)
  --target both    Install for both Claude Code and Codex (default)
  --target claude  Install into ~/.claude/skills only
  --target codex   Install into ~/.agents/skills only (real copy)
  --uninstall      Remove exactly what this installer created
  --dry-run        Print the actions without touching the filesystem
EOF
}

while [ "$#" -gt 0 ]; do
  case "${1}" in
    --lang)      LANG_MODE="${2:-}"; shift 2 ;;
    --target)    TARGET="${2:-}"; shift 2 ;;
    --uninstall) UNINSTALL="true"; shift ;;
    --dry-run)   DRY_RUN="true"; shift ;;
    -h|--help)   usage; exit 0 ;;
    *) echo "Unknown argument: ${1}" >&2; usage; exit 2 ;;
  esac
done

case "${LANG_MODE}" in zh|en) ;; *) echo "--lang must be zh or en" >&2; exit 2 ;; esac
case "${TARGET}" in claude|codex|both) ;; *) echo "--target must be claude, codex or both" >&2; exit 2 ;; esac

say() { echo "${1}"; }
run() { if [ "${DRY_RUN}" = "true" ]; then echo "  [dry-run] ${1}"; else eval "${1}"; fi; }

# Copy one skill folder into a destination, optionally overlaying the en/ mirror.
install_skill() { # $1 folder  $2 installed-name  $3 dest-base  $4 real|link  $5 link-source
  folder="${1}"; name="${2}"; base="${3}"; mode="${4}"; linksrc="${5:-}"
  src="${REPO}/${folder}"
  dest="${base}/${name}"
  if [ ! -d "${src}" ]; then echo "  skip ${folder} (source missing)" >&2; return 0; fi

  if [ "${mode}" = "link" ]; then
    run "rm -rf '${dest}'"
    run "mkdir -p '${base}'"
    run "ln -s '${linksrc}' '${dest}'"
    echo "  linked ${name} -> ${linksrc}"
    return 0
  fi

  run "rm -rf '${dest}'"
  run "mkdir -p '${base}'"
  run "cp -R '${src}' '${dest}'"
  if [ "${LANG_MODE}" = "en" ] && [ -d "${REPO}/en/${folder}" ]; then
    run "cp -R '${REPO}/en/${folder}/.' '${dest}/'"
    echo "  installed ${name} (en overlay)"
  else
    echo "  installed ${name}"
  fi
}

remove_skill() { # $1 installed-name  $2 dest-base
  dest="${2}/${1}"
  if [ -e "${dest}" ] || [ -L "${dest}" ]; then
    run "rm -rf '${dest}'"
    echo "  removed ${dest}"
  fi
}

COUNT=0
if [ "${UNINSTALL}" = "true" ]; then
  say "Uninstalling fables (target=${TARGET})..."
  for pair in ${MAPPINGS}; do
    name="${pair##*:}"
    if [ "${TARGET}" = "claude" ] || [ "${TARGET}" = "both" ]; then remove_skill "${name}" "${CLAUDE_BASE}"; fi
    if [ "${TARGET}" = "codex" ]  || [ "${TARGET}" = "both" ]; then remove_skill "${name}" "${CODEX_BASE}"; fi
    COUNT=$((COUNT + 1))
  done
  say "────────────────────────────"
  say "Uninstalled ${COUNT} skills."
  [ "${DRY_RUN}" = "true" ] && say "(dry-run: nothing was changed)"
  exit 0
fi

say "Installing fables (lang=${LANG_MODE}, target=${TARGET})..."
for pair in ${MAPPINGS}; do
  folder="${pair%%:*}"; name="${pair##*:}"
  if [ "${TARGET}" = "codex" ]; then
    # Codex-only: install a real copy directly under ~/.agents/skills.
    install_skill "${folder}" "${name}" "${CODEX_BASE}" real
  else
    # claude or both: real copy under ~/.claude/skills first.
    install_skill "${folder}" "${name}" "${CLAUDE_BASE}" real
    if [ "${TARGET}" = "both" ]; then
      # Codex points at the Claude copy via symlink (single source of truth).
      install_skill "${folder}" "${name}" "${CODEX_BASE}" link "${CLAUDE_BASE}/${name}"
    fi
  fi
  COUNT=$((COUNT + 1))
done

say "────────────────────────────"
say "Installed ${COUNT} skills."
[ "${TARGET}" = "claude" ] || [ "${TARGET}" = "both" ] && say "  Claude Code: ${CLAUDE_BASE}"
[ "${TARGET}" = "codex" ]  || [ "${TARGET}" = "both" ] && say "  Codex:       ${CODEX_BASE}"
if [ "${DRY_RUN}" = "true" ]; then
  say "(dry-run: nothing was changed)"
else
  say ""
  say "Next steps:"
  say "  1. Open Claude Code (or Codex) in any repo — skills auto-trigger from their description."
  say "  2. Or invoke one explicitly, e.g.  /android-dev-playbook  or  /harness-writing"
  say "  3. Health check the collection anytime:  ${REPO}/healthcheck.sh"
fi
