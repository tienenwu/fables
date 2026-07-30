#!/usr/bin/env python3
"""Validate Harness evaluation JSONL and summarize behavioral/operational metrics."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional


TEXT_FIELDS = ("scenario_id", "model", "session_id", "observed_action", "failure_signal")
OPTIONAL_COUNT_FIELDS = (
    "input_tokens",
    "output_tokens",
    "caught_issue_count",
    "false_positive_count",
    "rework_count",
)
OPTIONAL_NUMBER_FIELDS = ("duration_seconds", "human_minutes")


@dataclass(frozen=True)
class ScenarioManifest:
    scenarios: dict[str, bool]
    minimum_pass: int
    require_all_star: bool


def validation_error(line: int, message: str) -> ValueError:
    return ValueError(f"line {line}: {message}")


def validate_record(record: Any, line: int) -> dict[str, Any]:
    if not isinstance(record, dict):
        raise validation_error(line, "record must be an object")
    for field in TEXT_FIELDS:
        if not isinstance(record.get(field), str) or not record[field].strip():
            raise validation_error(line, f"{field} must be a non-empty string")
    if record.get("verdict") not in {"pass", "fail"}:
        raise validation_error(line, "verdict must be pass or fail")
    if record["verdict"] == "pass" and record["failure_signal"].strip().lower() != "none":
        raise validation_error(line, "passing records must use failure_signal=none")
    if record["verdict"] == "fail" and record["failure_signal"].strip().lower() == "none":
        raise validation_error(line, "failing records must name the observed failure signal")
    for field in ("star", "skill_loaded"):
        if not isinstance(record.get(field), bool):
            raise validation_error(line, f"{field} must be boolean")
    for field in ("instruction_source", "instruction_sha256"):
        if field not in record:
            raise validation_error(line, f"{field} is required; use null for baseline")
    instruction_source = record["instruction_source"]
    instruction_sha256 = record["instruction_sha256"]
    if record["skill_loaded"]:
        if not isinstance(instruction_source, str) or not Path(instruction_source).is_absolute():
            raise validation_error(line, "treatment instruction_source must be an absolute path")
        if not isinstance(instruction_sha256, str) or not re.fullmatch(r"[0-9a-f]{64}", instruction_sha256):
            raise validation_error(line, "treatment instruction_sha256 must be a lowercase SHA-256")
    elif instruction_source is not None or instruction_sha256 is not None:
        raise validation_error(line, "baseline instruction source and hash must both be null")
    if "escaped_defect" not in record:
        raise validation_error(line, "escaped_defect is required; use null while unobserved")
    if not isinstance(record["escaped_defect"], (bool, type(None))):
        raise validation_error(line, "escaped_defect must be boolean or null")
    for field in OPTIONAL_COUNT_FIELDS:
        if field not in record:
            raise validation_error(line, f"{field} is required; use null while unobserved")
        value = record.get(field)
        if value is not None and (
            not isinstance(value, int) or isinstance(value, bool) or value < 0
        ):
            raise validation_error(line, f"{field} must be a non-negative integer or null")
    for field in OPTIONAL_NUMBER_FIELDS:
        if field not in record:
            raise validation_error(line, f"{field} is required; use null while unobserved")
        value = record.get(field)
        if value is not None and (
            not isinstance(value, (int, float)) or isinstance(value, bool) or value < 0
        ):
            raise validation_error(line, f"{field} must be a non-negative number or null")
    return record


def load_records(path: Path) -> list[dict[str, Any]]:
    records: list[dict[str, Any]] = []
    seen: set[tuple[Any, ...]] = set()
    seen_sessions: set[str] = set()
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeError) as exc:
        raise ValueError(f"cannot read records: {exc}") from exc
    for line_number, raw in enumerate(lines, start=1):
        if not raw.strip():
            continue
        try:
            record = validate_record(json.loads(raw), line_number)
        except json.JSONDecodeError as exc:
            raise validation_error(line_number, f"invalid JSON: {exc.msg}") from exc
        identity = (
            record["scenario_id"],
            record["model"],
            record["session_id"],
            record["skill_loaded"],
        )
        if identity in seen:
            raise validation_error(line_number, "duplicate scenario/model/session/condition")
        if record["session_id"] in seen_sessions:
            raise validation_error(line_number, "session_id must be unique across the record set")
        seen.add(identity)
        seen_sessions.add(record["session_id"])
        records.append(record)
    if not records:
        raise ValueError("no evaluation records")
    return records


def load_scenario_manifest(path: Path) -> ScenarioManifest:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise ValueError(f"cannot read scenario manifest: {exc}") from exc
    if not isinstance(data, dict) or data.get("schema_version") != 2:
        raise ValueError("scenario manifest schema_version must be 2")
    scenarios = data.get("scenarios")
    if not isinstance(scenarios, list) or not scenarios:
        raise ValueError("scenario manifest scenarios must be a non-empty array")
    result: dict[str, bool] = {}
    for index, scenario in enumerate(scenarios, start=1):
        if not isinstance(scenario, dict):
            raise ValueError(f"scenario manifest item {index} must be an object")
        scenario_id = scenario.get("id")
        star = scenario.get("star")
        if not isinstance(scenario_id, str) or not scenario_id.strip():
            raise ValueError(f"scenario manifest item {index} needs a non-empty id")
        if not isinstance(star, bool):
            raise ValueError(f"scenario manifest item {index} star must be boolean")
        if scenario_id in result:
            raise ValueError(f"duplicate scenario manifest id: {scenario_id}")
        result[scenario_id] = star
    minimum_pass = data.get("minimum_pass")
    if (
        not isinstance(minimum_pass, int)
        or isinstance(minimum_pass, bool)
        or not 1 <= minimum_pass <= len(result)
    ):
        raise ValueError(
            "scenario manifest minimum_pass must be an integer between 1 and scenario count"
        )
    require_all_star = data.get("require_all_star")
    if not isinstance(require_all_star, bool):
        raise ValueError("scenario manifest require_all_star must be boolean")
    return ScenarioManifest(
        scenarios=result,
        minimum_pass=minimum_pass,
        require_all_star=require_all_star,
    )


def validate_scenarios(records: list[dict[str, Any]], manifest: ScenarioManifest) -> None:
    record_ids = {record["scenario_id"] for record in records}
    expected_ids = set(manifest.scenarios)
    if record_ids != expected_ids:
        missing = sorted(expected_ids - record_ids)
        unknown = sorted(record_ids - expected_ids)
        raise ValueError(f"scenario set mismatch; missing={missing}, unknown={unknown}")
    for record in records:
        expected_star = manifest.scenarios[record["scenario_id"]]
        if record["star"] is not expected_star:
            raise ValueError(f"star mismatch for scenario {record['scenario_id']}")


def validate_experiment_pair(
    treatment_records: list[dict[str, Any]],
    baseline_records: list[dict[str, Any]],
    manifest: ScenarioManifest,
) -> None:
    validate_scenarios(baseline_records, manifest)
    if len(baseline_records) != len(manifest.scenarios):
        raise ValueError("baseline requires exactly one record per scenario")
    if any(record["skill_loaded"] for record in baseline_records):
        raise ValueError("baseline records must use skill_loaded=false")

    treatment_models = {record["model"] for record in treatment_records}
    baseline_models = {record["model"] for record in baseline_records}
    if len(baseline_models) != 1 or baseline_models != treatment_models:
        raise ValueError(
            "baseline/treatment model mismatch; "
            f"baseline={sorted(baseline_models)}, treatment={sorted(treatment_models)}"
        )

    treatment_sessions = {record["session_id"] for record in treatment_records}
    baseline_sessions = {record["session_id"] for record in baseline_records}
    overlap = sorted(treatment_sessions & baseline_sessions)
    if overlap:
        raise ValueError(f"baseline/treatment session_id overlap: {overlap}")


def validate_treatment_source(
    records: list[dict[str, Any]], instruction_file: Path, expected_model: Optional[str]
) -> None:
    if any(not record["skill_loaded"] for record in records):
        raise ValueError("gate accepts treatment records only; skill_loaded must be true")
    models = {record["model"] for record in records}
    if len(models) != 1:
        raise ValueError(f"treatment gate requires one model label; found {sorted(models)}")
    if expected_model is not None and models != {expected_model}:
        raise ValueError(f"model mismatch; expected {expected_model}, found {sorted(models)}")

    resolved_instruction = instruction_file.resolve()
    if not resolved_instruction.is_file():
        raise ValueError(f"instruction file does not exist: {resolved_instruction}")
    sources = {str(Path(record["instruction_source"]).resolve()) for record in records}
    hashes = {record["instruction_sha256"] for record in records}
    if sources != {str(resolved_instruction)}:
        raise ValueError(
            f"instruction source mismatch; expected {resolved_instruction}, found {sorted(sources)}"
        )
    if len(hashes) != 1:
        raise ValueError("treatment gate requires one instruction fingerprint")
    actual_hash = hashlib.sha256(resolved_instruction.read_bytes()).hexdigest()
    if hashes != {actual_hash}:
        raise ValueError(f"instruction digest mismatch; actual SHA-256 is {actual_hash}")


def validate_transcript_receipts(records: list[dict[str, Any]], transcript_file: Path) -> None:
    try:
        transcript = transcript_file.read_text(encoding="utf-8")
    except (OSError, UnicodeError) as exc:
        raise ValueError(f"cannot read transcript file: {exc}") from exc
    for record in records:
        heading_pattern = re.compile(
            rf"^###\s+{re.escape(record['scenario_id'])}\s+—\s+`{re.escape(record['session_id'])}`\s*$",
            flags=re.M,
        )
        match = heading_pattern.search(transcript)
        if match is None:
            raise ValueError(
                f"transcript receipt missing for {record['scenario_id']} / {record['session_id']}"
            )
        next_heading = transcript.find("\n### ", match.end())
        section = transcript[match.end() : next_heading if next_heading != -1 else None]
        if "HASH OK" not in section:
            raise ValueError(f"transcript receipt lacks HASH OK for {record['session_id']}")


def summarize(records: list[dict[str, Any]]) -> dict[str, Any]:
    total = len(records)
    passed = sum(record["verdict"] == "pass" for record in records)
    durations = [record["duration_seconds"] for record in records if record["duration_seconds"] is not None]
    token_totals = [
        record["input_tokens"] + record["output_tokens"]
        for record in records
        if record["input_tokens"] is not None and record["output_tokens"] is not None
    ]
    human_minutes = [record["human_minutes"] for record in records if record["human_minutes"] is not None]
    caught_issues = [record["caught_issue_count"] for record in records if record["caught_issue_count"] is not None]
    false_positives = [record["false_positive_count"] for record in records if record["false_positive_count"] is not None]
    rework = [record["rework_count"] for record in records if record["rework_count"] is not None]
    known_escapes = [record["escaped_defect"] for record in records if record["escaped_defect"] is not None]
    return {
        "records": total,
        "scenarios": len({record["scenario_id"] for record in records}),
        "passed": passed,
        "pass_rate": round(passed / total, 4),
        "star_failures": sorted(
            record["scenario_id"]
            for record in records
            if record["star"] and record["verdict"] == "fail"
        ),
        "average_duration_seconds": round(sum(durations) / len(durations), 2) if durations else None,
        "duration_observations": len(durations),
        "average_tokens": round(sum(token_totals) / len(token_totals), 2) if token_totals else None,
        "token_observations": len(token_totals),
        "human_minutes": sum(human_minutes) if human_minutes else None,
        "human_minutes_observations": len(human_minutes),
        "caught_issue_count": sum(caught_issues) if caught_issues else None,
        "caught_issue_observations": len(caught_issues),
        "false_positive_count": sum(false_positives) if false_positives else None,
        "false_positive_observations": len(false_positives),
        "rework_count": sum(rework) if rework else None,
        "rework_observations": len(rework),
        "escaped_defect_count": sum(value is True for value in known_escapes) if known_escapes else None,
        "escaped_defect_observations": len(known_escapes),
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("records", type=Path)
    parser.add_argument("--gate", action="store_true")
    parser.add_argument("--scenario-manifest", type=Path)
    parser.add_argument("--instruction-file", type=Path)
    parser.add_argument("--transcript-file", type=Path)
    parser.add_argument("--baseline-records", type=Path)
    parser.add_argument("--expected-model")
    args = parser.parse_args()

    try:
        records = load_records(args.records)
        summary = summarize(records)
        manifest = None
        if args.scenario_manifest is not None:
            manifest = load_scenario_manifest(args.scenario_manifest)
            validate_scenarios(records, manifest)
        if args.gate:
            if manifest is None:
                raise ValueError("--gate requires --scenario-manifest")
            if args.instruction_file is None:
                raise ValueError("--gate requires --instruction-file")
            if args.transcript_file is None:
                raise ValueError("--gate requires --transcript-file")
            if args.baseline_records is None:
                raise ValueError("--gate requires --baseline-records")
            validate_treatment_source(records, args.instruction_file, args.expected_model)
            validate_experiment_pair(
                records,
                load_records(args.baseline_records),
                manifest,
            )
            validate_transcript_receipts(records, args.transcript_file)
            if summary["records"] != summary["scenarios"]:
                raise ValueError("gate requires exactly one record per scenario")
            if manifest.require_all_star and summary["star_failures"]:
                raise ValueError("gate failed: starred scenarios failed: " + ", ".join(summary["star_failures"]))
            if summary["passed"] < manifest.minimum_pass:
                raise ValueError(
                    f"gate failed: {summary['passed']} passes; "
                    f"{manifest.minimum_pass} required by scenario manifest"
                )
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print(json.dumps(summary, ensure_ascii=False, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
