#!/usr/bin/env python3
"""Write a scrubbed global-rule candidate into the private store. Does not edit the repo."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from onu_review_lib import now_iso, store_for


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Prepare a global rule for a pull request")
    parser.add_argument("--pattern", required=True)
    parser.add_argument("--kind", choices=("detect", "suppress"), required=True)
    parser.add_argument("--category", default="correctness")
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--store", type=Path)
    args = parser.parse_args(argv)
    rule = {
        "pattern": args.pattern,
        "kind": args.kind,
        "category": args.category,
        "prepared": now_iso(),
    }
    scrub = Path(__file__).resolve().parent / "scrub-check.py"
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".json", delete=False) as handle:
        json.dump(rule, handle)
        temporary = Path(handle.name)
    checked = subprocess.run([sys.executable, str(scrub), str(temporary)], check=False)
    text = temporary.read_text(encoding="utf-8")
    temporary.unlink(missing_ok=True)
    if checked.returncode != 0:
        return checked.returncode
    root = args.store or store_for(args.repo)
    dest = root / "promotions" / f"{now_iso().replace(':', '')}.json"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(text if text.endswith("\n") else text + "\n", encoding="utf-8")
    print(f"candidate: {dest}")
    print("Open a pull request to add this abstract rule to assets/global-rules.json. This script did not edit the repo.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
