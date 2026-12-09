"""Shared paths and JSONL helpers for onu-review. No network."""

from __future__ import annotations

import hashlib
import json
import os
import subprocess
from datetime import date, datetime, timezone
from pathlib import Path

CRITICAL = {"security", "data-loss", "validation", "leak"}
VERDICTS = {"fixed", "wrong", "intentional", "not_matter"}
WRONG_REASONS = {
    "false_positive",
    "misunderstood",
    "already_handled",
    "out_of_diff",
    "duplicate",
    "other",
}
HUMAN_SOURCES = {"pr-comment", "reaction", "label"}
ACTIVE_CAP = 40
TTL_DAYS = 90
SIMILARITY = 0.8


def today() -> str:
    return date.today().isoformat()


def now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def store_root() -> Path:
    override = os.environ.get("ONU_REVIEW_HOME")
    if override:
        return Path(override)
    return Path.home() / ".local" / "share" / "onu-review"


def repo_id(repo: Path | None) -> str:
    material = ""
    if repo is not None:
        try:
            result = subprocess.run(
                ["git", "-C", str(repo), "remote", "get-url", "origin"],
                check=False,
                capture_output=True,
                text=True,
            )
            material = result.stdout.strip()
        except OSError:
            material = ""
        if not material:
            material = repo.name
    if not material:
        material = "unknown"
    return hashlib.sha256(material.encode()).hexdigest()[:16]


def store_dir(repo: Path | None) -> Path:
    return store_root() / repo_id(repo)


def store_for(repo: Path | None) -> Path:
    path = store_dir(repo)
    path.mkdir(parents=True, exist_ok=True)
    return path


def read_jsonl(path: Path) -> list[dict]:
    if not path.is_file():
        return []
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line:
            rows.append(json.loads(line))
    return rows


def append_jsonl(path: Path, row: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a", encoding="utf-8") as handle:
        handle.write(json.dumps(row, ensure_ascii=False) + "\n")


def write_json(path: Path, payload: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def tokens(text: str) -> set[str]:
    return {part for part in text.lower().split() if part}


def jaccard(left: str, right: str) -> float:
    a = tokens(left)
    b = tokens(right)
    if not a or not b:
        return 0.0
    return len(a & b) / len(a | b)


def skill_root() -> Path:
    return Path(__file__).resolve().parent.parent


def seed_dir() -> Path:
    return skill_root() / "eval" / "seed"
