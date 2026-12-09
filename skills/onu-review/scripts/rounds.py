#!/usr/bin/env python3
"""Stage 7. At most 3 rounds. Later rounds require a delta."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

from onu_review_lib import store_for


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Advance a review round")
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--store", type=Path)
    parser.add_argument("--review-id", required=True)
    parser.add_argument("--delta", action="store_true")
    args = parser.parse_args(argv)
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,80}", args.review_id):
        print("rounds: review-id must be one path segment", file=sys.stderr)
        return 2
    root = args.store or store_for(args.repo)
    path = root / "rounds" / f"{args.review_id}.json"
    state = {"round": 0}
    if path.is_file():
        state = json.loads(path.read_text(encoding="utf-8"))
    nxt = int(state.get("round") or 0) + 1
    if nxt > 3:
        print("rounds: already used 3 rounds", file=sys.stderr)
        return 2
    if nxt > 1 and not args.delta:
        print("rounds: later rounds look at the delta only; pass --delta", file=sys.stderr)
        return 2
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({"round": nxt}) + "\n", encoding="utf-8")
    print(f"round: {nxt}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
