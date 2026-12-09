#!/usr/bin/env python3
"""Append learnings and activate rules that the seed eval does not regress."""

from __future__ import annotations

import argparse
import json
import sys
import uuid
from collections import Counter
from datetime import date, timedelta
from pathlib import Path

from onu_review_lib import (
    ACTIVE_CAP,
    CRITICAL,
    HUMAN_SOURCES,
    SIMILARITY,
    TTL_DAYS,
    VERDICTS,
    WRONG_REASONS,
    append_jsonl,
    jaccard,
    read_jsonl,
    store_for,
    today,
    write_json,
)


def learning_path(root: Path) -> Path:
    return root / "learnings.jsonl"


def rules_path(root: Path) -> Path:
    return root / "rules.json"


def log_path(root: Path) -> Path:
    return root / "activation-log.jsonl"


def signals_path(root: Path) -> Path:
    return root / "human-signals.jsonl"


def load_rules(root: Path) -> list[dict]:
    path = rules_path(root)
    if not path.is_file():
        return []
    return json.loads(path.read_text(encoding="utf-8")).get("rules", [])


def save_rules(root: Path, rules: list[dict]) -> None:
    write_json(rules_path(root), {"rules": rules})


def log_event(root: Path, action: str, pattern: str, kind: str) -> None:
    append_jsonl(
        log_path(root),
        {"date": today(), "action": action, "pattern": pattern, "kind": kind},
    )


def regression(pattern: str, seed: Path) -> bool:
    cases_path = seed / "cases.json"
    if not cases_path.is_file():
        return False
    cases = json.loads(cases_path.read_text(encoding="utf-8"))
    needle = pattern.lower()
    for case in cases:
        for finding in case.get("expected", []):
            if finding.get("severity", "Important") != "Important":
                continue
            haystack = f"{finding.get('pattern', '')}\n{finding.get('scenario', '')}".lower()
            if needle and needle in haystack:
                return True
    return False


def kind_for(rows: list[dict]) -> str:
    counts = Counter(row["verdict"] for row in rows)
    if counts["fixed"] >= counts["wrong"] + counts["intentional"] + counts["not_matter"]:
        return "detect"
    return "suppress"


def add_learning(root: Path, args: argparse.Namespace) -> int:
    if args.verdict not in VERDICTS:
        print("verdict must be fixed, wrong, intentional, or not_matter", file=sys.stderr)
        return 2
    if args.verdict == "wrong" and args.reason not in WRONG_REASONS:
        print("wrong verdicts need a reason code", file=sys.stderr)
        return 2
    rows = read_jsonl(learning_path(root))
    evidence = 1 + sum(1 for row in rows if row.get("pattern") == args.pattern)
    row = {
        "id": uuid.uuid4().hex[:12],
        "date": today(),
        "scope": args.scope,
        "lang": args.lang,
        "category": args.category,
        "severity": args.severity,
        "pattern": args.pattern,
        "verdict": args.verdict,
        "reason": args.reason if args.verdict == "wrong" else "",
        "model": args.model,
        "effort": args.effort,
        "tokens": args.tokens,
        "evidence_count": evidence,
        "last_confirmed": today(),
    }
    if args.proof:
        row["proof"] = args.proof
    if args.closure:
        row["closure"] = args.closure
    append_jsonl(learning_path(root), row)
    print(row["id"])
    return 0


def add_signal(root: Path, args: argparse.Namespace) -> int:
    if args.source not in HUMAN_SOURCES:
        print("source must be pr-comment, reaction, or label", file=sys.stderr)
        return 2
    append_jsonl(
        signals_path(root),
        {"date": today(), "pattern": args.pattern, "source": args.source},
    )
    print("signal recorded")
    return 0


def tick(root: Path, seed: Path) -> int:
    rows = read_jsonl(learning_path(root))
    rules = load_rules(root)
    by_pattern: dict[str, list[dict]] = {}
    for row in rows:
        by_pattern.setdefault(row["pattern"], []).append(row)
    signals = {row["pattern"] for row in read_jsonl(signals_path(root))}
    prevented = {
        pattern
        for pattern, group in by_pattern.items()
        if any(row.get("closure") in {"lint", "tests"} for row in group)
    }
    if prevented:
        still = []
        for rule in rules:
            if rule.get("pattern") in prevented:
                log_event(root, "deleted", rule.get("pattern") or "", rule.get("kind") or "detect")
                continue
            still.append(rule)
        rules = still
    known = {rule["pattern"]: rule for rule in rules}

    for pattern, group in by_pattern.items():
        if pattern in prevented:
            continue
        if len(group) < 3:
            continue
        kind = kind_for(group)
        category = group[-1].get("category") or "other"
        if kind == "suppress":
            if category in CRITICAL or pattern not in signals:
                continue
            if regression(pattern, seed):
                if pattern not in known:
                    blocked_rule = {
                        "id": uuid.uuid4().hex[:12],
                        "pattern": pattern,
                        "kind": kind,
                        "category": category,
                        "active": False,
                        "human_origin": True,
                        "evidence_count": len(group),
                        "last_confirmed": group[-1]["last_confirmed"],
                    }
                    rules.append(blocked_rule)
                    known[pattern] = blocked_rule
                    log_event(root, "blocked", pattern, kind)
                continue
        current = known.get(pattern)
        if current and current.get("active"):
            current["last_confirmed"] = group[-1]["last_confirmed"]
            current["evidence_count"] = len(group)
            continue
        rule = {
            "id": uuid.uuid4().hex[:12],
            "pattern": pattern,
            "kind": kind,
            "category": category,
            "active": True,
            "human_origin": pattern in signals,
            "evidence_count": len(group),
            "last_confirmed": group[-1]["last_confirmed"],
        }
        if current:
            rule["id"] = current["id"]
            rules = [item for item in rules if item["pattern"] != pattern]
        rules.append(rule)
        known[pattern] = rule
        log_event(root, "activated", pattern, kind)

    cutoff = date.today() - timedelta(days=TTL_DAYS)
    for rule in rules:
        if not rule.get("active"):
            continue
        confirmed = date.fromisoformat(rule["last_confirmed"])
        if confirmed < cutoff:
            rule["active"] = False
            log_event(root, "deactivated", rule["pattern"], rule["kind"])

    active = [rule for rule in rules if rule.get("active")]
    active.sort(key=lambda rule: rule.get("evidence_count", 0), reverse=True)
    for left in active:
        for right in active:
            if left is right or not left.get("active") or not right.get("active"):
                continue
            if left["kind"] != right["kind"]:
                continue
            if jaccard(left["pattern"], right["pattern"]) >= SIMILARITY:
                drop = right if left["evidence_count"] >= right["evidence_count"] else left
                drop["active"] = False
                log_event(root, "merged", drop["pattern"], drop["kind"])
    active = [rule for rule in rules if rule.get("active")]
    if len(active) > ACTIVE_CAP:
        ranked = sorted(active, key=lambda rule: rule.get("evidence_count", 0))
        for rule in ranked[: len(active) - ACTIVE_CAP]:
            rule["active"] = False
            log_event(root, "deactivated", rule["pattern"], rule["kind"])

    save_rules(root, rules)
    suggestions = [pattern for pattern, group in by_pattern.items() if sum(1 for row in group if row["verdict"] == "fixed") >= 5]
    print(json.dumps({"active": sum(1 for rule in rules if rule.get("active")), "lint_candidates": suggestions}))
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Learnings and rule activation")
    parser.add_argument("command", choices=("add", "signal", "tick", "show"))
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--store", type=Path)
    parser.add_argument("--pattern", default="")
    parser.add_argument("--proof", default="", choices=("", "ran", "traced", "none"))
    parser.add_argument(
        "--closure",
        default="",
        choices=("", "design", "types", "lint", "tests", "docs"),
    )
    parser.add_argument("--verdict", default="fixed")
    parser.add_argument("--reason", default="")
    parser.add_argument("--category", default="correctness")
    parser.add_argument("--severity", default="Important")
    parser.add_argument("--scope", default="repo")
    parser.add_argument("--lang", default="any")
    parser.add_argument("--model", default="")
    parser.add_argument("--effort", default="")
    parser.add_argument("--tokens", type=int, default=0)
    parser.add_argument("--source", default="")
    parser.add_argument("--seed", type=Path)
    args = parser.parse_args(argv)
    root = args.store or store_for(args.repo)
    root.mkdir(parents=True, exist_ok=True)
    if args.command == "add":
        if not args.pattern:
            parser.error("--pattern is required")
        return add_learning(root, args)
    if args.command == "signal":
        if not args.pattern:
            parser.error("--pattern is required")
        return add_signal(root, args)
    if args.command == "show":
        json.dump({"rules": load_rules(root), "learnings": len(read_jsonl(learning_path(root)))}, sys.stdout, indent=2)
        sys.stdout.write("\n")
        return 0
    seed = args.seed or (Path(__file__).resolve().parent.parent / "eval" / "seed")
    return tick(root, seed)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
