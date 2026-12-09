#!/usr/bin/env bash
# Detect ktlint, detekt, and the Gradle test task. Run only those, in that order.
# Never installs. A missing wrapper or tool is a skip. Compact JSON on stdout.
set -euo pipefail

exec python3 - "$@" <<'PY'
import argparse
import json
import subprocess
import sys
from pathlib import Path


def compact(text: str, repo: Path) -> str:
    text = text.replace(str(repo), ".")
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    clipped = [line[:180] for line in lines[-8:]]
    return " | ".join(clipped)[:800]


def step(tool: str, result: str, reason: str = "", summary: str = "") -> dict:
    item = {"tool": tool, "result": result}
    if reason:
        item["reason"] = reason
    if summary:
        item["summary"] = summary
    return item


def without_comments(text: str) -> str:
    out: list[str] = []
    index = 0
    size = len(text)
    while index < size:
        if text.startswith("/*", index):
            end = text.find("*/", index + 2)
            if end == -1:
                break
            index = end + 2
            continue
        if text.startswith("//", index):
            end = text.find("\n", index)
            index = size if end == -1 else end
            continue
        if text.startswith('"""', index) or text.startswith("'''", index):
            quote = text[index:index + 3]
            end = text.find(quote, index + 3)
            if end == -1:
                out.append(text[index:])
                break
            out.append(text[index:end + 3])
            index = end + 3
            continue
        char = text[index]
        if char in "\"'":
            out.append(char)
            index += 1
            while index < size:
                if text[index] == "\\":
                    out.append(text[index:index + 2])
                    index += 2
                    continue
                out.append(text[index])
                if text[index] == char:
                    index += 1
                    break
                index += 1
            continue
        out.append(char)
        index += 1
    return "".join(out)


def gradle_text(repo: Path) -> str:
    parts: list[str] = []
    for name in (
        "build.gradle",
        "build.gradle.kts",
        "settings.gradle",
        "settings.gradle.kts",
        "pom.xml",
    ):
        path = repo / name
        if path.is_file() and path.stat().st_size <= 1_000_000:
            parts.append(path.read_text(encoding="utf-8", errors="replace"))
    catalog = repo / "gradle"
    if catalog.is_dir():
        for path in catalog.glob("*"):
            if path.is_file() and path.suffix in {".toml", ".gradle", ".kts"} and path.stat().st_size <= 1_000_000:
                parts.append(path.read_text(encoding="utf-8", errors="replace"))
    return without_comments("\n".join(parts)).lower()


def execute(cmd: list[str], repo: Path) -> tuple[int, str]:
    try:
        completed = subprocess.run(
            cmd,
            cwd=repo,
            capture_output=True,
            text=True,
            timeout=120,
            check=False,
        )
    except subprocess.TimeoutExpired as exc:
        stdout = exc.stdout or ""
        stderr = exc.stderr or ""
        if isinstance(stdout, bytes):
            stdout = stdout.decode("utf-8", "replace")
        if isinstance(stderr, bytes):
            stderr = stderr.decode("utf-8", "replace")
        return 124, compact(stdout + stderr + "\ntimeout", repo)
    except OSError as exc:
        return 127, compact(str(exc), repo)
    return completed.returncode, compact(completed.stdout + completed.stderr, repo)


def gradle_cmd(repo: Path, task: str) -> list[str]:
    return ["bash", str(repo / "gradlew"), "--no-daemon", task]


def run_tasks(repo: Path, tasks: list[str], dry_run: bool, reason: str) -> dict:
    tool = "test"
    if dry_run:
        return step(tool, "dry-run", reason)
    summaries: list[str] = []
    for task in tasks:
        code, summary = execute(gradle_cmd(repo, task), repo)
        if summary:
            summaries.append(f"{task}: {summary}")
        if code != 0:
            return step(tool, "fail", reason, " | ".join(summaries)[:800] or f"{task} exit {code}")
    return step(tool, "pass", reason, " | ".join(summaries)[:800])


def main() -> int:
    parser = argparse.ArgumentParser(prog="verify-kotlin.sh", description="Run the Kotlin checks this project already has")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    args = parser.parse_args()
    repo = args.repo.resolve()
    if not repo.is_dir():
        print("verify-kotlin: repo is not a directory", file=sys.stderr)
        return 2

    text = gradle_text(repo)
    wrapper = (repo / "gradlew").is_file()
    maven_only = (repo / "pom.xml").is_file() and not any(
        (repo / name).is_file() for name in ("build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts")
    )
    steps: list[dict] = []

    def tool_step(tool: str, mentioned: bool, task: str) -> dict:
        if not text:
            return step(tool, "skip", "not a Gradle project")
        if maven_only and not wrapper:
            return step(tool, "skip", "maven project; this script runs Gradle tasks only")
        if not mentioned:
            return step(tool, "skip", f"{tool} is not configured")
        if not wrapper:
            return step(tool, "skip", "gradle wrapper not found")
        if args.dry_run:
            return step(tool, "dry-run")
        code, summary = execute(gradle_cmd(repo, task), repo)
        if code == 0:
            return step(tool, "pass", summary=summary)
        return step(tool, "fail", summary=summary or f"exit {code}")

    steps.append(tool_step("ktlint", "ktlint" in text, "ktlintCheck"))
    steps.append(tool_step("detekt", "detekt" in text, "detekt"))

    has_test = "kotest" in text or "junit" in text or "kotlin.test" in text or "testimplementation" in text or (
        repo / "src" / "test"
    ).is_dir()
    konsist = "konsist" in text
    konsist_task = "konsistcheck" in text.replace("_", "").replace("-", "")
    note = "konsist declared; the test task runs it" if konsist else ""
    if not text:
        steps.append(step("test", "skip", "not a Gradle project"))
    elif maven_only and not wrapper:
        steps.append(step("test", "skip", "maven project; this script runs Gradle tasks only"))
    elif not has_test and not konsist:
        steps.append(step("test", "skip", "no test source or test dependency"))
    elif not wrapper:
        reason = "gradle wrapper not found"
        if note:
            reason = f"{reason}; {note}"
        steps.append(step("test", "skip", reason))
    else:
        tasks = ["test"]
        if konsist_task:
            tasks.append("konsistCheck")
            note = (note + "; also konsistCheck").strip("; ")
        steps.append(run_tasks(repo, tasks, args.dry_run, note))

    json.dump({"language": "kotlin", "dry_run": args.dry_run, "steps": steps}, sys.stdout)
    sys.stdout.write("\n")
    return 1 if any(item["result"] == "fail" for item in steps) else 0


if __name__ == "__main__":
    sys.exit(main())
PY
