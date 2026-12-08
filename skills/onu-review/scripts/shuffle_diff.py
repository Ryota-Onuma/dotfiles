#!/usr/bin/env python3
"""Shuffle file sections of a unified diff. The rubric stays outside this file."""

from __future__ import annotations

import argparse
import hashlib
import random
import sys
from pathlib import Path


def sections(text: str) -> list[str]:
    parts: list[str] = []
    current: list[str] = []
    for line in text.splitlines(keepends=True):
        if line.startswith("diff --git ") and current:
            parts.append("".join(current))
            current = [line]
        else:
            current.append(line)
    if current:
        parts.append("".join(current))
    return parts


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Reorder a unified diff by file")
    parser.add_argument("--diff", type=Path, required=True)
    parser.add_argument("--seed", default="onu-review")
    args = parser.parse_args(argv)
    text = args.diff.read_text(encoding="utf-8")
    parts = sections(text)
    digest = hashlib.sha256(args.seed.encode()).hexdigest()
    random.Random(digest).shuffle(parts)
    sys.stdout.write("".join(parts))
    if text and not text.endswith("\n"):
        sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
