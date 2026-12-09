#!/usr/bin/env python3
"""Stage 0. Collect a diff, drop generated files, cap size, plan checks, set depth."""

from __future__ import annotations

import argparse
import json
import re
import shlex
import subprocess
import sys
from pathlib import Path

LOCK_NAMES = {
    "package-lock.json",
    "pnpm-lock.yaml",
    "yarn.lock",
    "Cargo.lock",
    "go.sum",
    "poetry.lock",
    "composer.lock",
    "Gemfile.lock",
    "bun.lock",
}
GENERATED = ("/dist/", "/build/", "/vendor/", "/generated/", ".min.js", ".min.css")
HIGH = (
    "auth",
    "session",
    "payment",
    "billing",
    "migrat",
    "crypto",
    "permission",
    "acl",
)
DOC_OR_TEST = (".md", ".rst", ".txt")
HUNK_NEW = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)")
MARKERS = (
    "@ts-expect-error",
    "@ts-ignore",
    "eslint-disable",
    "biome-ignore",
    "@Suppress",
)


def run_git(repo: Path, args: list[str]) -> str:
    result = subprocess.run(
        ["git", "-C", str(repo), *args],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise SystemExit(result.stderr.strip() or "git failed")
    return result.stdout


def parse_diff(text: str) -> tuple[list[dict], list[dict]]:
    files: list[dict] = []
    added_lines: list[dict] = []
    current: dict | None = None
    new_line = 0
    for line in text.splitlines():
        if line.startswith("diff --git "):
            current = {"path": "", "added": 0, "removed": 0, "hunks": []}
            files.append(current)
            new_line = 0
            continue
        if current is None:
            continue
        if line.startswith("+++ b/"):
            current["path"] = line[6:]
        elif line.startswith("@@"):
            current["hunks"].append(line)
            match = HUNK_NEW.match(line)
            new_line = int(match.group(1)) if match else 0
        elif line.startswith("+") and not line.startswith("+++"):
            current["added"] += 1
            path = current["path"]
            if path and path != "/dev/null" and new_line:
                added_lines.append({"file": path, "line": new_line, "text": line[1:]})
            if new_line:
                new_line += 1
        elif line.startswith("-") and not line.startswith("---"):
            current["removed"] += 1
        elif line.startswith(" "):
            if new_line:
                new_line += 1
    kept = [item for item in files if item["path"] and item["path"] != "/dev/null"]
    kept_paths = {item["path"] for item in kept}
    return kept, [row for row in added_lines if row["file"] in kept_paths]


def suppression_hits(rows: list[dict]) -> list[dict]:
    hits = []
    for row in rows:
        text = row["text"]
        for marker in MARKERS:
            if marker in text:
                hits.append(
                    {
                        "file": row["file"],
                        "line": row["line"],
                        "marker": marker,
                        "text": text,
                    }
                )
    return hits


def excluded(path: str) -> bool:
    name = path.rsplit("/", 1)[-1]
    if name in LOCK_NAMES:
        return True
    lowered = f"/{path}"
    return any(part in lowered for part in GENERATED)


def depth_for(files: list[dict]) -> tuple[str, str]:
    if not files:
        return "low", "Quick"
    paths = [item["path"].lower() for item in files]
    if any(any(part in path for part in HIGH) for path in paths):
        return "high", "Deep"
    if all(path.endswith(DOC_OR_TEST) or "/test" in path or path.startswith("test") for path in paths):
        return "low", "Quick"
    return "medium", "Standard"


LANGUAGE_SUFFIXES = {
    ".ts": "typescript",
    ".tsx": "typescript",
    ".kt": "kotlin",
    ".kts": "kotlin",
}
TS_NPM = {"npm run lint", "npm run typecheck", "npm run test"}


def skills_root() -> Path:
    return Path(__file__).resolve().parent.parent.parent


def language_entries(files: list[dict]) -> list[dict]:
    ids: list[str] = []
    for item in files:
        lang = LANGUAGE_SUFFIXES.get(Path(item["path"]).suffix.lower())
        if lang and lang not in ids:
            ids.append(lang)
    root = skills_root()
    catalog = {
        "typescript": {
            "id": "typescript",
            "rubric": str(root / "onu-typescript" / "references" / "review.md"),
            "verify": str(root / "onu-typescript" / "scripts" / "verify-ts.sh"),
        },
        "kotlin": {
            "id": "kotlin",
            "rubric": str(root / "onu-kotlin" / "references" / "review.md"),
            "verify": str(root / "onu-kotlin" / "scripts" / "verify-kotlin.sh"),
        },
    }
    return [catalog[lang] for lang in ids]


def verify_commands(languages: list[dict], repo: Path | None) -> list[str]:
    if repo is None:
        return []
    commands = []
    for item in languages:
        script = item.get("verify")
        if script and Path(script).is_file():
            commands.append(f"bash {shlex.quote(script)} --repo {shlex.quote(str(repo))}")
    return commands


def planned_commands(repo: Path | None) -> list[str]:
    if repo is None or not repo.is_dir():
        return []
    commands: list[str] = []
    package = repo / "package.json"
    if package.is_file():
        try:
            data = json.loads(package.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            data = {}
        scripts = data.get("scripts") or {}
        for name in ("lint", "typecheck", "test"):
            if name in scripts:
                commands.append(f"npm run {name}")
    if (repo / "pyproject.toml").is_file() or (repo / "pytest.ini").is_file():
        commands.append("python3 -m pytest -q")
    makefile = repo / "Makefile"
    if makefile.is_file():
        text = makefile.read_text(encoding="utf-8", errors="replace")
        for name in ("lint", "typecheck", "test"):
            if re.search(rf"(?m)^[ \t]*{re.escape(name)}[ \t]*:(?![=:])", text):
                commands.append(f"make {name}")
    if (repo / "go.mod").is_file():
        commands.append("go test ./...")
    return commands


def command_timeout(command: str) -> int | None:
    # verify-*.sh already stops each step at 120s, and a project can have several.
    if "verify-ts.sh" in command or "verify-kotlin.sh" in command:
        return None
    return 120


def run_commands(commands: list[str], repo: Path) -> list[dict]:
    results = []
    for command in commands:
        try:
            completed = subprocess.run(
                command,
                cwd=repo,
                shell=True,
                check=False,
                capture_output=True,
                text=True,
                timeout=command_timeout(command),
            )
        except subprocess.TimeoutExpired as exc:
            stdout = exc.stdout or ""
            stderr = exc.stderr or ""
            if isinstance(stdout, bytes):
                stdout = stdout.decode("utf-8", "replace")
            if isinstance(stderr, bytes):
                stderr = stderr.decode("utf-8", "replace")
            results.append({"command": command, "exit": 124, "tail": (stdout + stderr + "\ntimeout")[-500:]})
            continue
        results.append(
            {
                "command": command,
                "exit": completed.returncode,
                "tail": (completed.stdout + completed.stderr)[-500:],
            }
        )
    return results


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Collect a review diff without a model")
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--base")
    parser.add_argument("--head")
    parser.add_argument("--diff", type=Path)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--max-lines", type=int, default=2000)
    args = parser.parse_args(argv)

    if args.diff:
        text = args.diff.read_text(encoding="utf-8")
    elif args.repo and args.base:
        head = args.head or "HEAD"
        text = run_git(args.repo, ["diff", "--unified", f"{args.base}...{head}"])
    elif args.repo:
        text = run_git(args.repo, ["diff", "--unified", "HEAD"])
        if not text.strip():
            text = run_git(args.repo, ["diff", "--unified", "--cached"])
    else:
        parser.error("pass --diff or --repo")

    parsed, added_lines = parse_diff(text)
    dropped = [item["path"] for item in parsed if excluded(item["path"])]
    kept = [item for item in parsed if not excluded(item["path"])]
    kept_paths = {item["path"] for item in kept}
    added_lines = [row for row in added_lines if row["file"] in kept_paths]
    changed = sum(item["added"] + item["removed"] for item in kept)
    risk, depth = depth_for(kept)
    languages = language_entries(kept)
    commands = planned_commands(args.repo)
    if any(item["id"] == "typescript" for item in languages):
        commands = [command for command in commands if command not in TS_NPM]
    commands = verify_commands(languages, args.repo) + commands
    packet = {
        "risk": risk,
        "depth": depth,
        "changed_lines": changed,
        "dropped": dropped,
        "files": kept,
        "languages": languages,
        "checks": commands,
        "check_results": [],
        "added_lines": added_lines,
        "suppressions": suppression_hits(added_lines),
    }
    if changed > args.max_lines:
        packet["action"] = "split"
        json.dump(packet, sys.stdout, indent=2)
        sys.stdout.write("\n")
        print(f"gate: {changed} changed lines exceeds {args.max_lines}; split the change", file=sys.stderr)
        return 2
    if args.dry_run:
        packet["check_results"] = [{"command": command, "planned": True} for command in commands]
    elif args.repo and commands:
        packet["check_results"] = run_commands(commands, args.repo)
    json.dump(packet, sys.stdout, indent=2)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
