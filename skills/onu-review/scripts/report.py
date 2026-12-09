#!/usr/bin/env python3
"""Stage 6. Count first, say when nothing was found, group by bug type."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from onu_review_lib import read_jsonl


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Render a review report")
    parser.add_argument("--findings", type=Path, required=True)
    parser.add_argument("--log", type=Path)
    parser.add_argument("--activations", type=Path)
    args = parser.parse_args(argv)

    payload = json.loads(args.findings.read_text(encoding="utf-8"))
    findings = payload.get("important", payload if isinstance(payload, list) else [])
    counts = payload.get("counts", {})
    important_count = counts.get("important", len(findings))
    print(f"Important: {important_count}")
    if important_count == 0:
        print("No findings.")
    else:
        groups: dict[str, list] = {}
        for finding in findings:
            groups.setdefault(finding.get("category") or "other", []).append(finding)
        for category, items in groups.items():
            print(f"\n## {category}")
            for finding in items:
                places = finding.get("locations")
                if not isinstance(places, list) or not places:
                    places = [{"file": finding.get("file"), "line": finding.get("line")}]
                where = ", ".join(
                    f"{item.get('file')}:{item.get('line')}"
                    for item in places
                    if isinstance(item, dict)
                )
                print(f"- {where} {finding['scenario']}")
                print(f"  evidence: {finding['evidence']}")
                proof = finding.get("proof")
                if isinstance(proof, dict) and proof.get("kind") == "ran":
                    output = " ".join(str(proof.get("output") or "").split())
                    if len(output) > 300:
                        output = output[:300] + "..."
                    print(f"  proof: ran {proof.get('command', '')} => {output}")
                elif isinstance(proof, dict) and proof.get("kind") == "traced":
                    print(f"  proof: traced {proof.get('ref', '')}")

    model = ""
    effort = ""
    tokens = 0
    if args.log and args.log.is_file():
        rows = read_jsonl(args.log)
        if rows:
            last = rows[-1]
            model = str(last.get("model") or "")
            effort = str(last.get("effort") or "")
            tokens = sum(int(row.get("tokens") or 0) for row in rows)
    print(f"\nmodel: {model or 'unrecorded'}")
    print(f"effort: {effort or 'unrecorded'}")
    print(f"tokens: {tokens}")

    if args.activations and args.activations.is_file():
        events = read_jsonl(args.activations)[-5:]
        if events:
            print("\n## rule changes")
            for event in events:
                print(f"- {event.get('date')} {event.get('action')} {event.get('pattern')}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
