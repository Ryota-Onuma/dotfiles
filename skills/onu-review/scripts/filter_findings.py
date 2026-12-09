#!/usr/bin/env python3
"""Stage 5. Dedupe, drop style, merge one cause, require proof for Important."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from onu_review_lib import CRITICAL

STYLE_PREFIXES = ("style", "format", "whitespace", "naming", "typo", "nitpick")
SEVERITY_RANK = {"Pre-existing": 1, "Nit": 2, "Important": 3}
TEST_DIRS = {"test", "tests", "__tests__", "spec"}
TYPE_SUFFIXES = (
    "Test.kt",
    "Tests.kt",
    "Test.kts",
    "Tests.kts",
    "Test.java",
    "Tests.java",
)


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


def test_path(path: str) -> bool:
    normalized = path.replace("\\", "/")
    name = normalized.rsplit("/", 1)[-1]
    lowered = name.lower()
    if lowered in {"test.py", "tests.py"} or lowered.startswith("test_"):
        return True
    if lowered.endswith("_test.py"):
        return True
    if any(name.endswith(suffix) for suffix in TYPE_SUFFIXES):
        return True
    if ".test." in lowered or ".spec." in lowered:
        return True
    parts = [part.lower() for part in normalized.split("/") if part]
    return any(part in TEST_DIRS for part in parts)


def about_tests(finding: dict) -> bool:
    if finding.get("focus") == "test":
        return True
    return test_path(str(finding.get("file") or ""))


def names_missed_bug(finding: dict) -> bool:
    return bool(str(finding.get("missed") or "").strip())


def valid_proof(finding: dict) -> bool:
    proof = finding.get("proof")
    if not isinstance(proof, dict):
        return False
    kind = proof.get("kind")
    if kind == "ran":
        return bool(str(proof.get("command") or "").strip()) and bool(str(proof.get("output") or "").strip())
    if kind == "traced":
        ref = str(proof.get("ref") or "").strip()
        file, sep, line = ref.rpartition(":")
        return bool(sep) and bool(file.strip()) and line.isdigit() and int(line) >= 1
    return False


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


def remember(ordered: list[dict], seen: set[tuple[str, int]], file: object, line: object) -> None:
    if not file or line in (None, ""):
        return
    try:
        number = int(line)
    except (TypeError, ValueError):
        return
    if number < 1:
        return
    key = (str(file), number)
    if key in seen:
        return
    seen.add(key)
    ordered.append({"file": str(file), "line": number})


def unique_locations(items: list[dict]) -> list[dict]:
    ordered: list[dict] = []
    seen: set[tuple[str, int]] = set()
    for item in items:
        if isinstance(item, dict):
            remember(ordered, seen, item.get("file"), item.get("line"))
    return ordered


def locations_of(finding: dict) -> list[dict]:
    ordered: list[dict] = []
    seen: set[tuple[str, int]] = set()
    remember(ordered, seen, finding.get("file"), finding.get("line"))
    for item in finding.get("locations") or []:
        if isinstance(item, dict):
            remember(ordered, seen, item.get("file"), item.get("line"))
    return ordered


def store_locations(finding: dict, locs: list[dict]) -> None:
    locs = unique_locations(locs)
    if not locs:
        return
    finding["file"] = locs[0]["file"]
    finding["line"] = locs[0]["line"]
    if len(locs) > 1:
        finding["locations"] = locs
    else:
        finding.pop("locations", None)


def absorb(anchor: dict, other: dict) -> None:
    if not valid_proof(anchor) and valid_proof(other):
        anchor["proof"] = other["proof"]
    if not names_missed_bug(anchor) and names_missed_bug(other):
        anchor["missed"] = other["missed"]
    if SEVERITY_RANK.get(str(other.get("severity")), 0) > SEVERITY_RANK.get(str(anchor.get("severity")), 0):
        anchor["severity"] = other["severity"]
    store_locations(anchor, locations_of(anchor) + locations_of(other))


def attach_pattern_hits(finding: dict, lines: list[dict]) -> None:
    pattern = str(finding.get("pattern") or "").strip()
    if pattern and pattern != finding.get("pattern"):
        finding["pattern"] = pattern
    locs = locations_of(finding)
    if pattern:
        for row in lines:
            if pattern in str(row.get("text") or ""):
                locs.append({"file": row.get("file"), "line": row.get("line")})
    store_locations(finding, locs)


def merge_causes(findings: list[dict], lines: list[dict]) -> list[dict]:
    merged: list[dict] = []
    index: dict[str, int] = {}
    for finding in findings:
        pattern = str(finding.get("pattern") or "").strip()
        if pattern:
            finding["pattern"] = pattern
            slot = index.get(pattern)
            if slot is not None:
                absorb(merged[slot], finding)
                continue
            index[pattern] = len(merged)
        merged.append(finding)
    for finding in merged:
        attach_pattern_hits(finding, lines)
    return merged


def apply_scope_and_proof(finding: dict, changed: set[str]) -> None:
    locs = locations_of(finding)
    if changed:
        inside = [loc for loc in locs if loc["file"] in changed]
        outside = [loc for loc in locs if loc["file"] not in changed]
        if not inside:
            finding["severity"] = "Pre-existing"
        elif finding.get("severity") == "Pre-existing":
            store_locations(finding, inside + outside)
            finding["severity"] = "Important"
    if finding.get("in_diff") is False:
        finding["severity"] = "Pre-existing"
    if finding.get("severity") == "Important" and not valid_proof(finding):
        finding["severity"] = "Nit"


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
    changed: set[str] = set()
    added: list[dict] = []
    if args.packet:
        packet = load(args.packet)
        if isinstance(packet, dict):
            changed = {item["path"] for item in packet.get("files", []) if item.get("path")}
            raw_lines = packet.get("added_lines") or []
            added = [row for row in raw_lines if isinstance(row, dict)]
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
        if not isinstance(finding, dict):
            dropped.append({"fingerprint": "", "why": "incomplete"})
            continue
        ident = fingerprint(finding)
        if not finding.get("file") or not finding.get("line") or not finding.get("scenario") or not finding.get("evidence"):
            dropped.append({"fingerprint": ident, "why": "incomplete"})
            continue
        if style_only(finding):
            dropped.append({"fingerprint": ident, "why": "style"})
            continue
        if about_tests(finding) and not names_missed_bug(finding):
            dropped.append({"fingerprint": ident, "why": "test"})
            continue
        if ident in seen or ident in prior:
            dropped.append({"fingerprint": ident, "why": "duplicate"})
            continue
        seen.add(ident)
        if suppressed(finding, rules):
            dropped.append({"fingerprint": ident, "why": "rule"})
            continue
        kept.append(finding)

    kept = merge_causes(kept, added)
    for finding in kept:
        apply_scope_and_proof(finding, changed)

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
