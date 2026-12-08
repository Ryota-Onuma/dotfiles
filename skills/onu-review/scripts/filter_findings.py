#!/usr/bin/env python3
"""Stage 5. Dedupe, drop style, apply rules, keep Important by default."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from onu_review_lib import CRITICAL

STYLE_PREFIXES = ("style", "format", "whitespace", "naming", "typo", "nitpick")


def load(path: Path) -> object:
    return json.loads(path.read_text(encoding="utf-8"))


def fingerprint(finding: dict) -> str:
    scenario = finding.get("scenario", "")[:80]
    return f"{finding.get('file')}|{finding.get('line')}|{finding.get('category')}|{scenario}"


def style_only(finding: dict) -> bool:
    if finding.get("style_only") or finding.get("category") == "style":
        return True
    scenario = str(finding.get("scenario", "")).strip().lower()
    return scenario.startswith(STYLE_PREFIXES)


def suppressed(finding: dict, rules: list[dict]) -> bool:
    category = finding.get("category")
    if category in CRITICAL:
        return False
    haystack = f"{finding.get('scenario', '')}\n{finding.get('evidence', '')}\n{finding.get('pattern', '')}"
    for rule in rules:
        if rule.get("kind") != "suppress" or not rule.get("active", True):
            continue
        if not rule.get("human_origin"):
            continue
        pattern = rule.get("pattern") or ""
        if pattern and pattern.lower() in haystack.lower():
            return True
    return False


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Filter review findings")
    parser.add_argument("--findings", type=Path, required=True)
    parser.add_argument("--packet", type=Path)
    parser.add_argument("--rules", type=Path)
    parser.add_argument("--prior", type=Path)
    parser.add_argument("--all", action="store_true")
    args = parser.parse_args(argv)

    findings = load(args.findings)
    if not isinstance(findings, list):
        raise SystemExit("findings must be a JSON list")
    changed = set()
    if args.packet:
        packet = load(args.packet)
        changed = {item["path"] for item in packet.get("files", [])}
    rules = []
    if args.rules and args.rules.is_file():
        payload = load(args.rules)
        rules = payload.get("rules", payload if isinstance(payload, list) else [])
    prior = set()
    if args.prior and args.prior.is_file():
        prior_payload = load(args.prior)
        prior = set(prior_payload if isinstance(prior_payload, list) else prior_payload.get("fingerprints", []))

    kept = []
    dropped = []
    seen = set()
    for finding in findings:
        ident = fingerprint(finding)
        if not finding.get("file") or not finding.get("line") or not finding.get("scenario") or not finding.get("evidence"):
            dropped.append({"fingerprint": ident, "why": "incomplete"})
            continue
        if style_only(finding):
            dropped.append({"fingerprint": ident, "why": "style"})
            continue
        if ident in seen or ident in prior:
            dropped.append({"fingerprint": ident, "why": "duplicate"})
            continue
        seen.add(ident)
        if changed and finding.get("file") not in changed:
            finding["severity"] = "Pre-existing"
        if finding.get("in_diff") is False:
            finding["severity"] = "Pre-existing"
        if suppressed(finding, rules):
            dropped.append({"fingerprint": ident, "why": "rule"})
            continue
        kept.append(finding)

    important = [item for item in kept if item.get("severity") == "Important"]
    result = {
        "important": important if not args.all else kept,
        "counts": {
            "important": sum(1 for item in kept if item.get("severity") == "Important"),
            "nit": sum(1 for item in kept if item.get("severity") == "Nit"),
            "pre_existing": sum(1 for item in kept if item.get("severity") == "Pre-existing"),
            "dropped": len(dropped),
        },
        "dropped": dropped,
        "fingerprints": [fingerprint(item) for item in important],
    }
    json.dump(result, sys.stdout, indent=2)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
