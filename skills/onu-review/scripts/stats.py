#!/usr/bin/env python3
"""Print resolution, wrong rate, recall, false alarms, rounds, and cost."""

from __future__ import annotations

import argparse
import json
import sys
from collections import defaultdict
from pathlib import Path

from onu_review_lib import read_jsonl, store_for

# Verified Google list prices for gemini-4-neon, USD per million tokens.
# Used only when a log row splits input and output. Other models stay unknown.
PRICES = {
    "gemini-4-neon": {"input": 3.0, "output": 15.0},
}


def rate(part: int, whole: int) -> str:
    if whole == 0:
        return "0"
    return f"{part / whole:.3f}"


def proof_kind(row: dict) -> str:
    raw = row.get("proof")
    if isinstance(raw, dict):
        raw = raw.get("kind")
    if raw in {"ran", "traced"}:
        return str(raw)
    return "none"


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Review metrics from the private store")
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--store", type=Path)
    args = parser.parse_args(argv)
    root = args.store or store_for(args.repo)
    learnings = read_jsonl(root / "learnings.jsonl") if root.is_dir() else []
    labeled = [row for row in learnings if row.get("verdict")]
    fixed = sum(1 for row in labeled if row["verdict"] == "fixed")
    wrong = sum(1 for row in labeled if row["verdict"] == "wrong")
    runs = read_jsonl(root / "runs.jsonl") if root.is_dir() else []
    by_review: dict[str, list[dict]] = defaultdict(list)
    for row in runs:
        by_review[row.get("review_id") or ""].append(row)
    tokens = sum(int(row.get("tokens") or 0) for row in runs)
    cost = 0.0
    cost_known = False
    for row in runs:
        price = PRICES.get(row.get("model") or "")
        if not price or "input_tokens" not in row or "output_tokens" not in row:
            continue
        cost += row["input_tokens"] / 1_000_000 * price["input"]
        cost += row["output_tokens"] / 1_000_000 * price["output"]
        cost_known = True
    rounds = []
    rounds_dir = root / "rounds"
    if rounds_dir.is_dir():
        for path in rounds_dir.glob("*.json"):
            rounds.append(int(json.loads(path.read_text(encoding="utf-8")).get("round") or 0))
    eval_path = root / "eval-report.json"
    recall = "unknown"
    false_alarms = "unknown"
    if eval_path.is_file():
        report = json.loads(eval_path.read_text(encoding="utf-8"))
        recall = str(report.get("recall", "unknown"))
        false_alarms = str(report.get("false_alarms", "unknown"))
    mean_rounds = f"{sum(rounds) / len(rounds):.2f}" if rounds else "0"
    reviews = len(by_review) or 0
    print(f"labeled: {len(labeled)}")
    print(f"resolution_rate: {rate(fixed, len(labeled))}")
    print(f"wrong_rate: {rate(wrong, len(labeled))}")
    by_proof: dict[str, list[dict]] = {kind: [] for kind in ("ran", "traced", "none")}
    for row in labeled:
        by_proof[proof_kind(row)].append(row)
    for kind in ("ran", "traced", "none"):
        group = by_proof[kind]
        false_positives = sum(
            1
            for row in group
            if row.get("verdict") == "wrong" and row.get("reason") == "false_positive"
        )
        print(f"false_positive_rate_{kind}: {rate(false_positives, len(group))}")
    print(f"recall: {recall}")
    print(f"false_alarms: {false_alarms}")
    print(f"rounds_to_pass: {mean_rounds}")
    print(f"tokens: {tokens}")
    print(f"reviews: {reviews}")
    if cost_known:
        print(f"cost_usd: {cost:.4f}")
        per = cost / reviews if reviews else cost
        print(f"cost_per_review_usd: {per:.4f}")
    else:
        print("cost: unknown")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
