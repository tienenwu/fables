#!/usr/bin/env python3
"""Render the three project Harness artifacts from the canonical core template."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path


SLOTS = {
    "safe_checks": (
        "已實跑且確認副作用安全的 lint/test/build 指令",
        "safe, actually-run lint/test/build commands",
    ),
    "baseline": ("基線位置與比對方式", "baseline and comparison method"),
    "project_high_risk_paths": ("專案特定高風險路徑", "project-specific paths"),
    "isolation": ("worktree／sandbox／無", "worktree/sandbox/none"),
    "isolation_fallback": ("不可用時如何保護既有改動", "how existing changes are protected"),
    "shell_tool": ("工具", "tool"),
    "side_effect_limits": ("副作用限制", "side-effect limits"),
    "semantic_reviewer": ("fresh agent／人工／無", "fresh agent/human/none"),
    "semantic_fallback": ("無時以 read-back 補足", "read-back fallback"),
    "executable_verifier": ("fresh agent／CI／主 agent", "fresh agent/CI/main agent"),
    "required_commands": ("必須實跑的命令", "commands that must run"),
    "adversarial_reviewer": (
        "另一模型家族／安全 reviewer／無",
        "other model family/security reviewer/none",
    ),
    "adversarial_fallback": ("無時揭露殘餘風險", "residual-risk disclosure"),
    "artifact_persistence": ("落檔能力", "write capability"),
    "initial_contract_rows": (
        "探勘所得；明文既有規則可 active，推論只能 candidate",
        "discovered rules; explicit rules may be active, inferences only candidate",
    ),
}

OUTPUTS = (
    Path(".claude/skills/harness/SKILL.md"),
    Path(".claude/skills/harness/references/pipelines.md"),
    Path("docs/contracts/README.md"),
)


def fail(message: str) -> None:
    raise ValueError(message)


def load_config(path: Path) -> dict[str, str]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        fail(f"cannot read config: {exc}")
    if not isinstance(data, dict):
        fail("config must be a JSON object")

    missing = sorted(key for key in SLOTS if not isinstance(data.get(key), str) or not data[key].strip())
    unknown = sorted(set(data) - set(SLOTS))
    if missing:
        fail(f"missing or empty config fields: {', '.join(missing)}")
    if unknown:
        fail(f"unknown config fields: {', '.join(unknown)}")
    return {key: data[key].strip() for key in SLOTS}


def render(template: str, config: dict[str, str]) -> list[str]:
    rendered = template
    for key, labels in SLOTS.items():
        matches = 0
        for label in labels:
            marker = "{{" + label + "}}"
            matches += rendered.count(marker)
            rendered = rendered.replace(marker, config[key])
        if matches == 0:
            fail(f"template is missing slot for config field: {key}")

    blocks = re.findall(r"^```markdown\n(.*?)\n```$", rendered, flags=re.MULTILINE | re.DOTALL)
    if len(blocks) < 3:
        fail(f"template must contain at least three markdown artifact blocks; found {len(blocks)}")
    artifacts = blocks[:3]
    for artifact in artifacts:
        unresolved = re.findall(r"{{[^}]+}}", artifact)
        if unresolved:
            fail(f"unresolved slots remain: {', '.join(sorted(set(unresolved)))}")
    return [artifact.rstrip() + "\n" for artifact in artifacts]


def write_artifacts(output: Path, artifacts: list[str]) -> None:
    destinations = [output / relative for relative in OUTPUTS]
    collisions = [str(path) for path in destinations if path.exists()]
    if collisions:
        fail("refusing to overwrite existing artifacts: " + ", ".join(collisions))

    for path, content in zip(destinations, artifacts):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--template", type=Path, required=True)
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    try:
        template = args.template.read_text(encoding="utf-8")
        config = load_config(args.config)
        artifacts = render(template, config)
        write_artifacts(args.output, artifacts)
    except (OSError, UnicodeError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    for relative in OUTPUTS:
        print(relative)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
