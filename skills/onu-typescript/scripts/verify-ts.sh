#!/usr/bin/env bash
# Detect Biome, tsc, typescript-eslint, and the test script. Run only those, in that order.
# Never installs. Missing tools are skips. Compact JSON on stdout.
set -euo pipefail

exec python3 - "$@" <<'PY'
import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ESLINT_CONFIGS = (
    "eslint.config.js",
    "eslint.config.mjs",
    "eslint.config.cjs",
    "eslint.config.ts",
    "eslint.config.mts",
    "eslint.config.cts",
    ".eslintrc",
    ".eslintrc.js",
    ".eslintrc.cjs",
    ".eslintrc.json",
    ".eslintrc.yml",
    ".eslintrc.yaml",
)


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


def local_bin(repo: Path, name: str) -> str | None:
    path = repo / "node_modules" / ".bin" / name
    if path.is_file():
        return str(path)
    return shutil.which(name)


def read_package(repo: Path) -> tuple[dict | None, str]:
    path = repo / "package.json"
    if not path.is_file():
        return None, ""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return None, "package.json is not valid JSON"
    if not isinstance(data, dict):
        return None, "package.json is not an object"
    return data, ""


def dep_names(package: dict | None) -> set[str]:
    if not package:
        return set()
    names: set[str] = set()
    for field in ("dependencies", "devDependencies", "optionalDependencies"):
        value = package.get(field) or {}
        if isinstance(value, dict):
            names.update(str(name) for name in value)
    return names


def tsconfig_target(repo: Path) -> tuple[Path | None, str]:
    direct = repo / "tsconfig.json"
    if direct.is_file():
        return direct, ""
    found = sorted(path for path in repo.glob("tsconfig.*.json") if path.is_file())
    if len(found) == 1:
        return found[0], ""
    if len(found) > 1:
        return None, "several tsconfig.*.json files and no tsconfig.json"
    return None, "no tsconfig"


def eslint_configured(repo: Path, names: set[str]) -> bool:
    if "typescript-eslint" in names or any(name.startswith("@typescript-eslint/") for name in names):
        return True
    for name in ESLINT_CONFIGS:
        path = repo / name
        if path.is_file() and "typescript-eslint" in path.read_text(encoding="utf-8", errors="replace"):
            return True
    return False


def test_command(repo: Path) -> tuple[list[str] | None, str]:
    if (repo / "pnpm-lock.yaml").is_file():
        binary = shutil.which("pnpm")
        return ([binary, "test"] if binary else None), ("" if binary else "pnpm is not installed")
    if (repo / "yarn.lock").is_file():
        binary = shutil.which("yarn")
        return ([binary, "test"] if binary else None), ("" if binary else "yarn is not installed")
    if (repo / "bun.lock").is_file() or (repo / "bun.lockb").is_file():
        binary = shutil.which("bun")
        return ([binary, "test"] if binary else None), ("" if binary else "bun is not installed")
    binary = shutil.which("npm")
    return ([binary, "test"] if binary else None), ("" if binary else "npm is not installed")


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


def plan_or_run(tool: str, reason_skip: str, cmd: list[str] | None, repo: Path, dry_run: bool) -> dict:
    if reason_skip:
        return step(tool, "skip", reason_skip)
    if cmd is None:
        return step(tool, "skip", "not installed")
    if dry_run:
        return step(tool, "dry-run")
    code, summary = execute(cmd, repo)
    if code == 0:
        return step(tool, "pass", summary=summary)
    return step(tool, "fail", summary=summary or f"exit {code}")


def main() -> int:
    parser = argparse.ArgumentParser(prog="verify-ts.sh", description="Run the TypeScript checks this project already has")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    args = parser.parse_args()
    repo = args.repo.resolve()
    if not repo.is_dir():
        print("verify-ts: repo is not a directory", file=sys.stderr)
        return 2

    package, package_error = read_package(repo)
    names = dep_names(package)
    steps: list[dict] = []

    biome_signal = (repo / "biome.json").is_file() or (repo / "biome.jsonc").is_file() or "@biomejs/biome" in names
    if package_error and not biome_signal:
        biome_reason = package_error
    elif not biome_signal:
        biome_reason = "biome is not configured"
    else:
        biome_bin = local_bin(repo, "biome")
        biome_reason = "" if biome_bin else "biome is not installed"
    biome_cmd = [local_bin(repo, "biome") or "", "check", "."] if not biome_reason else None
    if biome_cmd and not biome_cmd[0]:
        biome_reason = "biome is not installed"
        biome_cmd = None
    steps.append(plan_or_run("biome", biome_reason, biome_cmd, repo, args.dry_run))

    config, config_reason = tsconfig_target(repo)
    if config is None:
        tsc_reason = config_reason
        tsc_cmd = None
    else:
        tsc_bin = local_bin(repo, "tsc")
        if tsc_bin:
            tsc_reason = ""
            tsc_cmd = [tsc_bin, "--noEmit", "-p", str(config)]
        else:
            tsc_reason = "tsc is not installed"
            tsc_cmd = None
    steps.append(plan_or_run("tsc", tsc_reason, tsc_cmd, repo, args.dry_run))

    if package_error and not eslint_configured(repo, names):
        eslint_reason = package_error
        eslint_cmd = None
    elif not eslint_configured(repo, names):
        eslint_reason = "typescript-eslint is not configured"
        eslint_cmd = None
    else:
        eslint_bin = local_bin(repo, "eslint")
        if eslint_bin:
            eslint_reason = ""
            eslint_cmd = [eslint_bin, ".", "--max-warnings", "0"]
        else:
            eslint_reason = "eslint is not installed"
            eslint_cmd = None
    steps.append(plan_or_run("typescript-eslint", eslint_reason, eslint_cmd, repo, args.dry_run))

    scripts = (package or {}).get("scripts") or {}
    test_script = scripts.get("test") if isinstance(scripts, dict) else None
    if package_error:
        test_reason, test_cmd = package_error, None
    elif not isinstance(test_script, str) or not test_script.strip():
        test_reason, test_cmd = "no test script", None
    else:
        test_cmd, test_reason = test_command(repo)
    steps.append(plan_or_run("test", test_reason, test_cmd, repo, args.dry_run))

    json.dump({"language": "typescript", "dry_run": args.dry_run, "steps": steps}, sys.stdout)
    sys.stdout.write("\n")
    return 1 if any(item["result"] == "fail" for item in steps) else 0


if __name__ == "__main__":
    sys.exit(main())
PY
