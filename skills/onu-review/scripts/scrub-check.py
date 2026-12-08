#!/usr/bin/env python3
"""Flag paths, emails, internal hostnames, and token-like strings."""

from __future__ import annotations

import re
import sys
from pathlib import Path

EMAIL = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")
HOME_PATH = re.compile(r"(?:/Users|/home)/[A-Za-z0-9._\-]+")
INTERNAL_HOST = re.compile(r"\b[a-z0-9][a-z0-9\-.]*\.(?:internal|corp|intra|lan|local)\b", re.I)
TOKEN = re.compile(
    r"(?:ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-ant-[A-Za-z0-9_\-]{20,}|"
    r"sk-proj-[A-Za-z0-9_\-]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9\-]{10,}|"
    r"glpat-[A-Za-z0-9_\-]{20,})"
)
ALLOWED_EMAIL_DOMAINS = {"example.com", "example.org"}
SKIP_NAMES = {"scrub-check.py"}


def allowed_email(value: str) -> bool:
    domain = value.rsplit("@", 1)[-1].lower()
    return domain in ALLOWED_EMAIL_DOMAINS


def scan_text(text: str, path: Path) -> list[str]:
    hits = []
    for match in EMAIL.finditer(text):
        if not allowed_email(match.group(0)):
            hits.append(f"{path}: email")
    if HOME_PATH.search(text):
        hits.append(f"{path}: home path")
    if INTERNAL_HOST.search(text):
        hits.append(f"{path}: internal hostname")
    if TOKEN.search(text):
        hits.append(f"{path}: token-like string")
    return hits


def iter_files(root: Path) -> list[Path]:
    if root.is_file():
        return [root]
    files = []
    for path in root.rglob("*"):
        if not path.is_file():
            continue
        if path.name in SKIP_NAMES or path.suffix == ".pyc" or "__pycache__" in path.parts:
            continue
        files.append(path)
    return files


def main(argv: list[str]) -> int:
    if not argv:
        print("usage: scrub-check.py <file-or-dir> [...]", file=sys.stderr)
        return 2
    hits: list[str] = []
    for raw in argv:
        root = Path(raw)
        if not root.exists():
            print(f"scrub-check: missing {root}", file=sys.stderr)
            return 2
        for path in iter_files(root):
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                hits.append(f"{path}: not utf-8 text")
                continue
            hits.extend(scan_text(text, path))
    if hits:
        for hit in hits:
            print(hit, file=sys.stderr)
        return 1
    print(f"scrub-check: ok ({len(argv)} path(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
