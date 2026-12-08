#!/usr/bin/env python3
"""Score seed cases. Dry-run uses bundled predictions and does not call a model."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

from onu_review_lib import seed_dir, write_json


def key_of(finding: dict) -> tuple:
    return (finding.get("file"), finding.get("category"), finding.get("pattern") or finding.get("scenario"))


def score(cases: list[dict], predictions: dict) -> dict:
    expected_hits = 0
    matched = 0
    false_alarms = 0
    clean = 0
    for case in cases:
        predicted = predictions.get(case["id"], [])
        expected = case.get("expected", [])
        if case.get("clean"):
            clean += 1
            false_alarms += len(predicted)
            continue
        expected_keys = {key_of(item) for item in expected}
        predicted_keys = {key_of(item) for item in predicted}
        expected_hits += len(expected_keys)
        matched += len(expected_keys & predicted_keys)
    recall = 1.0 if expected_hits == 0 else matched / expected_hits
    return {
        "recall": round(recall, 3),
        "false_alarms": false_alarms,
        "clean_cases": clean,
        "expected": expected_hits,
        "matched": matched,
    }


WRITE_CHECKS = {
    "typescript": ["biome", "tsc", "typescript-eslint", "test"],
    "kotlin": ["ktlint", "detekt", "test"],
}


def write_tasks(seed: Path) -> tuple[list[dict], str]:
    path = seed / "write-tasks.json"
    if not path.is_file():
        return [], "missing write-tasks.json"
    payload = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(payload, list) or not payload:
        return [], "write-tasks.json must be a non-empty list"
    for task in payload:
        language = task.get("language")
        expected = task.get("expected_checks")
        if not task.get("id") or not str(task.get("task") or "").strip():
            return [], "a write task needs an id and a task"
        if expected != WRITE_CHECKS.get(language):
            return [], f"{task.get('id')}: expected_checks must match the verify script"
    return payload, ""


def regression(rules: list[dict], cases: list[dict]) -> list[str]:
    blocked = []
    for rule in rules:
        if rule.get("kind") != "suppress" or not rule.get("active", True):
            continue
        needle = (rule.get("pattern") or "").lower()
        if not needle:
            continue
        for case in cases:
            for finding in case.get("expected", []):
                if finding.get("severity", "Important") != "Important":
                    continue
                haystack = f"{finding.get('pattern', '')}\n{finding.get('scenario', '')}".lower()
                if needle in haystack:
                    blocked.append(rule["pattern"])
    return blocked


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Score onu-review seed cases")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--regression-check", action="store_true")
    parser.add_argument("--rules", type=Path)
    parser.add_argument("--seed", type=Path)
    parser.add_argument("--store", type=Path)
    args = parser.parse_args(argv)
    seed = args.seed or seed_dir()
    cases = json.loads((seed / "cases.json").read_text(encoding="utf-8"))
    if args.regression_check:
        payload = json.loads(args.rules.read_text(encoding="utf-8")) if args.rules else {"rules": []}
        rules = payload.get("rules", payload if isinstance(payload, list) else [])
        blocked = regression(rules, cases)
        if blocked:
            print("regression: " + ", ".join(blocked), file=sys.stderr)
            return 1
        print("regression-check: ok")
        return 0
    if not args.dry_run:
        print("eval-run: pass --dry-run (no model is called from this script)", file=sys.stderr)
        return 2
    tasks, task_error = write_tasks(seed)
    if task_error:
        print(f"eval-run: {task_error}", file=sys.stderr)
        return 1
    predictions = json.loads((seed / "fixture-predictions.json").read_text(encoding="utf-8"))
    report = score(cases, predictions)
    report["write_tasks"] = len(tasks)
    gate = Path(__file__).resolve().parent / "gate.py"
    for case in cases:
        diff = seed / case["diff"]
        completed = subprocess.run(
            [sys.executable, str(gate), "--diff", str(diff), "--dry-run"],
            check=False,
            capture_output=True,
            text=True,
        )
        report.setdefault("gate", {})[case["id"]] = completed.returncode
        if completed.returncode not in (0, 2):
            print(completed.stderr, file=sys.stderr)
            return completed.returncode
        language = case.get("language")
        if not language:
            continue
        packet = json.loads(completed.stdout)
        match = next((item for item in packet.get("languages", []) if item.get("id") == language), None)
        if match is None or not Path(match.get("rubric", "")).is_file():
            print(f"eval-run: {case['id']} did not load the {language} rubric", file=sys.stderr)
            return 1
    print(json.dumps(report, indent=2))
    if args.store:
        write_json(args.store / "eval-report.json", report)
    if report["recall"] < 1 or report["false_alarms"] != 0:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
