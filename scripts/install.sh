#!/usr/bin/env bash
# Link this repo into $HOME and write the owned tool settings.
#
# skills/<name>/
#   ~/.agents/skills/<name>   Cursor (Agents Window and Terminal UI)
#   ~/.claude/skills/<name>   Claude Code
# skills/onu-review/agents/
#   ~/.claude/agents/   ~/.cursor/agents/
# agents/core/AGENTS.md
#   ~/.claude/CLAUDE.md
# agents/claude/settings.json
#   owned keys merged into ~/.claude/settings.json (never a symlink)
#   the same denies translated into ~/.grok/config.toml [permission].rules
#
# ~/.cursor/skills and ~/.grok/skills are not linked. A tool that already
# reads ~/.agents/skills would list the same skill twice.
# Cursor User Rules are not a file. doctor prints the text to paste.
# ~/.cursor/cli-config.json, hooks, mcp.json, and permissions.json are not
# written. The current CLI reference puts permissions in ~/.grok/config.toml.
#
# A second run leaves a matching symlink or an already-applied settings file
# unchanged. A real file or directory is moved under
# ~/.local/share/dotfiles-skill-backups/ before it is replaced.
# Parent directories are never replaced.
#
# ./scripts/install.sh doctor prints drift and changes nothing.

set -euo pipefail

usage() {
  printf 'usage: ./scripts/install.sh [doctor]\n' >&2
  printf 'links skills and agents, writes Claude settings and Terminal UI deny rules\n' >&2
  printf 'doctor prints drift and changes nothing\n' >&2
}

mode=install
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi
if [[ "${1:-}" == "doctor" ]]; then
  mode=doctor
  shift
fi
if [[ $# -ne 0 ]]; then
  usage
  exit 2
fi

if [[ -z "${HOME:-}" || "$HOME" == "/" ]]; then
  printf 'install: HOME must be the target home directory\n' >&2
  exit 1
fi

SOURCE=${BASH_SOURCE[0]}
while [[ -L "$SOURCE" ]]; do
  DIR=$(cd "$(dirname "$SOURCE")" && pwd)
  LINK=$(readlink "$SOURCE")
  if [[ "$LINK" != /* ]]; then
    SOURCE="$DIR/$LINK"
  else
    SOURCE="$LINK"
  fi
done
ROOT=$(cd "$(dirname "$SOURCE")/.." && pwd)
ROOT_PHYS=$(cd "$ROOT" && pwd -P)
SKILLS_DIR="$ROOT/skills"
SKILLS_PHYS=$(cd "$SKILLS_DIR" && pwd -P)

INST_FILE="$ROOT/agents/core/AGENTS.md"
OWNED="$ROOT/agents/claude/settings.json"
INST_PHYS=""
if [[ -f "$INST_FILE" && ! -L "$INST_FILE" ]]; then
  INST_PHYS="$(cd "$(dirname "$INST_FILE")" && pwd -P)/$(basename "$INST_FILE")"
fi
if [[ "$mode" == "install" ]]; then
  if [[ -z "$INST_PHYS" ]]; then
    printf 'install: missing %s\n' "$INST_FILE" >&2
    exit 1
  fi
  if [[ ! -f "$OWNED" || -L "$OWNED" ]]; then
    printf 'install: missing %s\n' "$OWNED" >&2
    exit 1
  fi
  if ! command -v python3 >/dev/null 2>&1; then
    printf 'install: python3 is required to validate skills\n' >&2
    exit 1
  fi
  python3 "$ROOT/scripts/validate-skills.py" "$SKILLS_DIR"
fi

AGENTS_DIR="$HOME/.agents/skills"
CLAUDE_DIR="$HOME/.claude/skills"

shopt -s nullglob

ensure_parent() {
  local parent=$1
  if [[ -L "$parent" && ! -d "$parent" ]]; then
    printf 'install: %s is a symlink and not a directory\n' "$parent" >&2
    exit 1
  fi
  if [[ -e "$parent" && ! -d "$parent" ]]; then
    printf 'install: %s exists and is not a directory; leaving it untouched\n' "$parent" >&2
    exit 1
  fi
  if [[ ! -d "$parent" ]]; then
    mkdir -p "$parent"
  fi
}

physical_target() {
  local link=$1
  local raw=$2
  local abs
  if [[ "$raw" == /* ]]; then
    abs=$raw
  else
    abs=$(cd "$(dirname "$link")" && pwd)/$raw
  fi
  if [[ -d "$abs" ]]; then
    (cd "$abs" && pwd -P)
  else
    printf '%s\n' "$abs"
  fi
}

backup_and_replace() {
  local dest=$1
  local desired=$2
  local label=$3
  local name backup
  name=$(basename "$dest")
  backup="$HOME/.local/share/dotfiles-skill-backups/$(date -u +%Y%m%dT%H%M%SZ)-$$/$label/$name"
  mkdir -p "$(dirname "$backup")"
  mv "$dest" "$backup"
  if ! ln -s "$desired" "$dest"; then
    mv "$backup" "$dest"
    printf 'install: failed to link %s; restored %s\n' "$dest" "$backup" >&2
    exit 1
  fi
  printf 'backed up %s -> %s\n' "$dest" "$backup"
  printf 'linked %s -> %s\n' "$dest" "$desired"
}

link_one() {
  local parent=$1
  local name=$2
  local desired=$3
  local label=$4
  local dest current raw

  ensure_parent "$parent"
  dest="$parent/$name"

  if [[ -L "$SKILLS_DIR/$name" ]]; then
    printf 'install: %s is a symlink; keep a real directory in the repo\n' "$name" >&2
    exit 1
  fi

  if [[ -L "$dest" ]]; then
    raw=$(readlink "$dest")
    current=$(physical_target "$dest" "$raw")
    if [[ "$current" == "$desired" ]]; then
      printf 'unchanged %s\n' "$dest"
      return 0
    fi
    rm "$dest"
    ln -s "$desired" "$dest"
    printf 'updated %s -> %s\n' "$dest" "$desired"
    return 0
  fi

  if [[ -d "$dest" ]]; then
    current=$(cd "$dest" && pwd -P)
    if [[ "$current" == "$desired" ]]; then
      printf 'unchanged %s (already the skill directory)\n' "$dest"
      return 0
    fi
  fi

  if [[ -e "$dest" ]]; then
    backup_and_replace "$dest" "$desired" "$label"
    return 0
  fi

  ln -s "$desired" "$dest"
  printf 'linked %s -> %s\n' "$dest" "$desired"
}

link_leaf() {
  local dest=$1
  local desired=$2
  local label=$3
  local parent raw

  parent=$(dirname "$dest")
  ensure_parent "$parent"
  if [[ -L "$dest" ]]; then
    raw=$(readlink "$dest")
    if [[ "$raw" == "$desired" ]]; then
      printf 'unchanged %s\n' "$dest"
      return 0
    fi
    rm "$dest"
    ln -s "$desired" "$dest"
    printf 'updated %s -> %s\n' "$dest" "$desired"
    return 0
  fi
  if [[ -e "$dest" ]]; then
    backup_and_replace "$dest" "$desired" "$label"
    return 0
  fi
  ln -s "$desired" "$dest"
  printf 'linked %s -> %s\n' "$dest" "$desired"
}

file_desired() {
  local src=$1
  local base
  base=$(basename "$src")
  printf '%s\n' "$(cd "$(dirname "$src")" && pwd -P)/$base"
}

prune_stale() {
  local parent=$1
  local link base target
  [[ -d "$parent" ]] || return 0
  for link in "$parent"/*; do
    [[ -L "$link" ]] || continue
    base=$(basename "$link")
    target=$(readlink "$link")
    if [[ "$target" == "$SKILLS_PHYS/$base" && ! -d "$SKILLS_PHYS/$base" ]]; then
      rm "$link"
      printf 'removed stale %s\n' "$link"
    fi
  done
}

problems=0

drift() {
  printf '%s\n' "$1"
  problems=$((problems + 1))
}

note() {
  printf 'note %s\n' "$1"
}

parent_blocks() {
  local parent
  parent=$(dirname "$1")
  if [[ -e "$parent" && ! -d "$parent" ]]; then
    drift "unmanaged $parent"
    return 0
  fi
  return 1
}

check_dir_link() {
  local dest=$1 desired=$2 raw current
  parent_blocks "$dest" && return 0
  if [[ -L "$dest" ]]; then
    raw=$(readlink "$dest")
    if [[ ! -e "$dest" ]]; then
      drift "broken $dest -> $raw"
      return 0
    fi
    current=$(physical_target "$dest" "$raw")
    if [[ "$current" != "$desired" ]]; then
      drift "wrong $dest -> $raw"
    fi
    return 0
  fi
  if [[ -d "$dest" ]]; then
    current=$(cd "$dest" && pwd -P)
    if [[ "$current" != "$desired" ]]; then
      drift "unmanaged $dest"
    fi
    return 0
  fi
  if [[ -e "$dest" ]]; then
    drift "unmanaged $dest"
    return 0
  fi
  drift "missing $dest"
}

check_file_link() {
  local dest=$1 desired=$2 raw
  parent_blocks "$dest" && return 0
  if [[ -L "$dest" ]]; then
    raw=$(readlink "$dest")
    if [[ ! -e "$dest" ]]; then
      drift "broken $dest -> $raw"
      return 0
    fi
    if [[ "$raw" != "$desired" ]]; then
      drift "wrong $dest -> $raw"
    fi
    return 0
  fi
  if [[ -e "$dest" ]]; then
    drift "unmanaged $dest"
    return 0
  fi
  drift "missing $dest"
}

real_file() {
  local path=$1 raw dir i=0
  while [[ -L "$path" && $i -lt 8 ]]; do
    raw=$(readlink "$path")
    if [[ "$raw" != /* ]]; then
      dir=$(cd "$(dirname "$path")" && pwd) || {
        printf '%s\n' "$path"
        return 0
      }
      raw="$dir/$raw"
    fi
    path=$raw
    i=$((i + 1))
  done
  if [[ -d "$path" ]]; then
    (cd "$path" && pwd -P)
    return 0
  fi
  if [[ -e "$path" ]]; then
    dir=$(cd "$(dirname "$path")" && pwd -P) || {
      printf '%s\n' "$path"
      return 0
    }
    printf '%s/%s\n' "$dir" "$(basename "$path")"
    return 0
  fi
  printf '%s\n' "$path"
}

report_stale_skills() {
  local parent=$1 link base target
  [[ -d "$parent" ]] || return 0
  for link in "$parent"/*; do
    [[ -L "$link" ]] || continue
    base=$(basename "$link")
    target=$(readlink "$link")
    if [[ "$target" == "$SKILLS_PHYS/$base" && ! -d "$SKILLS_PHYS/$base" ]]; then
      drift "stale $link"
    fi
  done
}

report_stale_files() {
  local parent=$1 prefix=$2 link base target
  [[ -d "$parent" ]] || return 0
  for link in "$parent"/*; do
    [[ -L "$link" ]] || continue
    base=$(basename "$link")
    target=$(readlink "$link")
    if [[ "$target" == "$prefix/$base" && ! -e "$target" ]]; then
      drift "stale $link"
    fi
  done
}

lexical_abs() {
  local input=$1 part
  local -a raw parts=()
  IFS=/ read -r -a raw <<< "${input#/}"
  for part in "${raw[@]}"; do
    if [[ -z "$part" || "$part" == "." ]]; then
      continue
    fi
    if [[ "$part" == ".." ]]; then
      if ((${#parts[@]})); then
        unset 'parts[-1]'
      fi
      continue
    fi
    parts+=("$part")
  done
  local joined="" item
  for item in "${parts[@]}"; do
    joined+="/$item"
  done
  printf '%s\n' "${joined:-/}"
}

codex_link_owned() {
  local dest=$1 raw target root
  [[ -L "$dest" ]] || return 1
  raw=$(readlink "$dest")
  if [[ "$raw" != /* ]]; then
    raw="$(dirname "$dest")/$raw"
  fi
  target=$(lexical_abs "$raw")
  if [[ -n "$INST_PHYS" && "$target" == "$INST_PHYS" ]]; then
    return 0
  fi
  root="$SKILLS_PHYS/onu-review/agents/codex"
  [[ "$target" == "$root" || "$target" == "$root"/* ]]
}

report_codex_link() {
  local dest=$1
  if codex_link_owned "$dest"; then
    drift "stale $dest"
  fi
}

drop_codex_link() {
  local dest=$1
  if codex_link_owned "$dest"; then
    rm "$dest"
    printf 'removed %s\n' "$dest"
  fi
}

check_agent_dir() {
  local src_dir=$1 dest_dir=$2 src base
  [[ -d "$src_dir" ]] || return 0
  for src in "$src_dir"/*; do
    [[ -f "$src" ]] || continue
    base=$(basename "$src")
    check_file_link "$dest_dir/$base" "$(file_desired "$src")"
  done
}

apply_settings() {
  local output status
  if ! command -v python3 >/dev/null 2>&1; then
    if [[ "$mode" == "doctor" ]]; then
      drift "missing python3"
      return 0
    fi
    printf 'install: python3 is required to write settings\n' >&2
    exit 1
  fi
  set +e
  output=$(python3 - "$mode" "$OWNED" "$HOME/.claude/settings.json" "$HOME/.grok/config.toml" "$HOME/.local/share/dotfiles-skill-backups" <<'PY'
import json
import os
import sys
import time
import tomllib
from pathlib import Path

mode, owned_path, claude_path, grok_path, backup_root = sys.argv[1:6]
owned_file = Path(owned_path)
claude_file = Path(claude_path)
grok_file = Path(grok_path)
backup = Path(backup_root)

def emit(line):
    print(line)

def fail(message):
    print(message, file=sys.stderr)
    raise SystemExit(1)

def load_owned():
    if not owned_file.is_file() or owned_file.is_symlink():
        if mode == "doctor":
            emit(f"missing {owned_file}")
            return None
        fail(f"install: missing {owned_file}")
    try:
        data = json.loads(owned_file.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        fail(f"install: {owned_file} is not valid JSON")
    if not isinstance(data, dict) or "model" in data:
        fail(f"install: {owned_file} must be an object and must not set model")
    effort = data.get("effortLevel")
    deny = (data.get("permissions") or {}).get("deny") if isinstance(data.get("permissions"), dict) else None
    if not isinstance(effort, str) or not effort or not isinstance(deny, list) or not deny:
        fail(f"install: {owned_file} needs effortLevel and permissions.deny")
    if not all(isinstance(rule, str) and rule for rule in deny):
        fail(f"install: {owned_file} deny entries must be strings")
    return data

def claude_problem(path, text, owned):
    if path.is_symlink():
        return f"broken {path}" if not path.exists() else f"unmanaged {path}"
    if path.is_dir() or (path.exists() and not path.is_file()):
        return f"unmanaged {path}"
    if not path.is_file():
        return f"missing {path}"
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return f"broken {path}"
    if not isinstance(data, dict):
        return f"broken {path}"
    perms = data.get("permissions")
    if perms is not None and not isinstance(perms, dict):
        return f"broken {path}"
    deny = perms.get("deny") if isinstance(perms, dict) else None
    if deny is not None and not isinstance(deny, list):
        return f"broken {path}"
    found = []
    if data.get("effortLevel") != owned["effortLevel"]:
        found.append(f"settings {path} effortLevel")
    have = [item for item in (deny or []) if isinstance(item, str)]
    for rule in owned["permissions"]["deny"]:
        if rule not in have:
            found.append(f"settings {path} deny")
            break
    return "\n".join(found)

def merge_claude(data, owned):
    merged = dict(data)
    merged["effortLevel"] = owned["effortLevel"]
    perms = dict(merged.get("permissions") or {})
    deny = list(perms.get("deny") or [])
    have = {item for item in deny if isinstance(item, str)}
    for rule in owned["permissions"]["deny"]:
        if rule not in have:
            deny.append(rule)
    perms["deny"] = deny
    merged["permissions"] = perms
    return merged

def dump_json(data):
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"

def read_text(path):
    try:
        if path.is_symlink() or path.is_file():
            return path.read_text(encoding="utf-8")
    except OSError:
        return ""
    return ""

def backup_path(path, label):
    stamp = time.strftime("%Y%m%dT%H%M%SZ", time.gmtime())
    dest = backup / f"{stamp}-{os.getpid()}" / label / path.name
    dest.parent.mkdir(parents=True, exist_ok=True)
    os.rename(path, dest)
    emit(f"backed up {path} -> {dest}")

def write_text(path, text, label):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp-dotfiles")
    tmp.write_text(text, encoding="utf-8")
    replacing = path.is_symlink() or path.exists()
    try:
        if replacing:
            backup_path(path, label)
        os.replace(tmp, path)
    except Exception:
        if tmp.exists():
            tmp.unlink()
        raise
    if tmp.exists():
        tmp.unlink()
    emit(("updated " if replacing else "wrote ") + str(path))

def terminal_rules(owned):
    translated = []
    for raw in owned["permissions"]["deny"]:
        if raw.startswith("Bash(") and raw.endswith(")") and len(raw) > 6:
            translated.append({"action": "deny", "tool": "bash", "pattern": raw[5:-1]})
        elif raw.startswith("Read(") and raw.endswith(")") and len(raw) > 6:
            translated.append({"action": "deny", "tool": "read", "pattern": raw[5:-1]})
        else:
            fail(f"install: {owned_file} deny entry is not Bash(...) or Read(...)")
    return translated

def rule_in(existing, rule):
    for item in existing:
        if not isinstance(item, dict):
            continue
        if str(item.get("action") or "").lower() != rule["action"]:
            continue
        if str(item.get("tool") or "").lower() != rule["tool"]:
            continue
        if item.get("pattern") == rule["pattern"]:
            return True
    return False

def code_only(line):
    out = []
    index = 0
    size = len(line)
    while index < size:
        char = line[index]
        if char == "#":
            newline = line.find("\n", index)
            if newline == -1:
                break
            out.append("\n")
            index = newline + 1
            continue
        if char in "\"'":
            if line.startswith(char * 3, index):
                end = line.find(char * 3, index + 3)
                if end == -1:
                    out.append(line[index:])
                    break
                out.append(line[index:end + 3])
                index = end + 3
                continue
            out.append(char)
            index += 1
            while index < size:
                if char == '"' and line[index] == "\\":
                    out.append(line[index:index + 2])
                    index += 2
                    continue
                out.append(line[index])
                if line[index] == char:
                    index += 1
                    break
                index += 1
            continue
        out.append(char)
        index += 1
    return "".join(out).strip()

def array_end(content):
    depth = 0
    index = 0
    size = len(content)
    while index < size:
        char = content[index]
        if char == "#":
            newline = content.find("\n", index)
            index = size if newline == -1 else newline + 1
            continue
        if char in "\"'":
            if content.startswith(char * 3, index):
                end = content.find(char * 3, index + 3)
                if end == -1:
                    return None
                index = end + 3
                continue
            index += 1
            closed = False
            while index < size:
                if char == '"' and content[index] == "\\":
                    index += 2
                    continue
                if content[index] == char:
                    index += 1
                    closed = True
                    break
                index += 1
            if not closed:
                return None
            continue
        if char == "[":
            depth += 1
        elif char == "]":
            depth -= 1
            if depth == 0:
                return index
        index += 1
    return None

def rule_literal(rule):
    return (
        "{ action = "
        + json.dumps(rule["action"])
        + ", tool = "
        + json.dumps(rule["tool"])
        + ", pattern = "
        + json.dumps(rule["pattern"])
        + " }"
    )

def splice_array(content, missing):
    end = array_end(content)
    if end is None:
        return None
    prefix = content[:end]
    suffix = content[end:]
    addition = "".join("  " + rule_literal(rule) + ",\n" for rule in missing)
    if "\n" in prefix:
        code = code_only(prefix).rstrip()
        if code and not code.endswith(",") and not code.endswith("["):
            stripped = prefix.rstrip()
            prefix = stripped + "," + prefix[len(stripped):]
        if not prefix.endswith("\n"):
            prefix += "\n"
        return prefix + addition + suffix
    body = prefix[1:].rstrip()
    if body and not body.endswith(","):
        body += ","
    spacer = " " if body else ""
    inline = ", ".join(rule_literal(rule) for rule in missing)
    return "[" + body + spacer + inline + suffix

def rules_tables(rules):
    chunks = []
    for rule in rules:
        chunks.append(
            "[[permission.rules]]\n"
            + "action = "
            + json.dumps(rule["action"])
            + "\n"
            + "tool = "
            + json.dumps(rule["tool"])
            + "\n"
            + "pattern = "
            + json.dumps(rule["pattern"])
            + "\n"
        )
    return "\n".join(chunks)

def permission_span(lines):
    header = None
    for index, line in enumerate(lines):
        if code_only(line) == "[permission]":
            header = index
            break
    if header is None:
        return None
    end = len(lines)
    for index in range(header + 1, len(lines)):
        code = code_only(lines[index])
        if code.startswith("[") and code.endswith("]") and not code.startswith("[["):
            end = index
            break
    return header, end

def find_rules_array(lines, start, end):
    for index in range(start, end):
        code = code_only(lines[index])
        if not code.startswith("rules") or "=" not in code:
            continue
        if code.split("=", 1)[0].strip() != "rules":
            continue
        blob = lines[index]
        last = index
        bracket = blob.find("[")
        while bracket == -1 or array_end(blob[bracket:]) is None:
            last += 1
            if last >= end:
                return None
            blob += lines[last]
            if bracket == -1:
                bracket = blob.find("[")
        return index, last, blob, bracket
    return None

def ensure_toml(text, needed):
    try:
        data = tomllib.loads(text) if text.strip() else {}
    except tomllib.TOMLDecodeError:
        return None
    if not isinstance(data, dict):
        return None
    perm = data.get("permission")
    if perm is None:
        existing = []
    elif isinstance(perm, dict):
        existing = perm.get("rules")
        if existing is None:
            existing = []
        elif not isinstance(existing, list):
            return None
    else:
        return None
    missing = [rule for rule in needed if not rule_in(existing, rule)]
    if not missing:
        return text
    if not text.strip():
        return rules_tables(missing) + "\n"
    lines = text.splitlines(keepends=True)
    span = permission_span(lines)
    if span is not None:
        header, end = span
        found = find_rules_array(lines, header + 1, end)
        if found is not None:
            index, last, blob, bracket = found
            updated = splice_array(blob[bracket:], missing)
            if updated is None:
                return None
            lines[index:last + 1] = [blob[:bracket] + updated]
            return "".join(lines)
    base = text if text.endswith("\n") else text + "\n"
    if base.strip() and not base.endswith("\n\n"):
        base += "\n"
    return base + rules_tables(missing) + "\n"

def grok_problem(path, owned):
    needed = terminal_rules(owned)
    if path.is_symlink():
        return f"broken {path}" if not path.exists() else f"unmanaged {path}"
    if path.is_dir() or (path.exists() and not path.is_file()):
        return f"unmanaged {path}"
    if not path.is_file():
        return f"missing {path}"
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except (tomllib.TOMLDecodeError, OSError):
        return f"broken {path}"
    perm = data.get("permission") if isinstance(data, dict) else None
    if perm is not None and not isinstance(perm, dict):
        return f"broken {path}"
    rules = perm.get("rules") if isinstance(perm, dict) else None
    if rules is not None and not isinstance(rules, list):
        return f"broken {path}"
    for rule in needed:
        if not rule_in(rules or [], rule):
            return f"settings {path} rules"
    return ""

owned = load_owned()
if mode == "doctor":
    if owned is not None:
        problem = claude_problem(claude_file, read_text(claude_file) if claude_file.exists() or claude_file.is_symlink() else "", owned)
        if problem:
            emit(problem)
        problem = grok_problem(grok_file, owned)
        if problem:
            emit(problem)
    raise SystemExit(0)

if owned is None:
    fail(f"install: missing {owned_file}")

claude_text = read_text(claude_file) if claude_file.exists() or claude_file.is_symlink() else ""
problem = claude_problem(claude_file, claude_text, owned) if claude_file.exists() or claude_file.is_symlink() else ""
if problem.startswith("broken") and claude_file.is_file() and not claude_file.is_symlink():
    fail(f"install: {claude_file} is not usable JSON; leaving it untouched")
if problem == "" and claude_file.is_file() and not claude_file.is_symlink():
    emit(f"unchanged {claude_file}")
else:
    if claude_text.strip():
        try:
            current = json.loads(claude_text)
        except json.JSONDecodeError:
            fail(f"install: {claude_file} is not usable JSON; leaving it untouched")
        if not isinstance(current, dict):
            fail(f"install: {claude_file} is not a JSON object; leaving it untouched")
    else:
        current = {}
    write_text(claude_file, dump_json(merge_claude(current, owned)), "claude-settings")

grok_text = read_text(grok_file) if grok_file.exists() or grok_file.is_symlink() else ""
problem = grok_problem(grok_file, owned) if grok_file.exists() or grok_file.is_symlink() else ""
if problem.startswith("broken") and grok_file.is_file() and not grok_file.is_symlink():
    fail(f"install: {grok_file} is not usable TOML; leaving it untouched")
if problem == "" and grok_file.is_file() and not grok_file.is_symlink():
    emit(f"unchanged {grok_file}")
else:
    needed = terminal_rules(owned)
    updated = ensure_toml(grok_text, needed)
    if updated is None:
        fail(f"install: cannot merge permission rules into {grok_file}; leaving it untouched")
    try:
        parsed = tomllib.loads(updated)
    except tomllib.TOMLDecodeError:
        fail(f"install: merged {grok_file} is not valid TOML; leaving it untouched")
    perm = parsed.get("permission") if isinstance(parsed, dict) else None
    have = perm.get("rules") if isinstance(perm, dict) else None
    if not isinstance(have, list):
        fail(f"install: merged {grok_file} is missing a deny rule; leaving it untouched")
    for rule in needed:
        if not rule_in(have, rule):
            fail(f"install: merged {grok_file} is missing a deny rule; leaving it untouched")
    if updated == grok_text and grok_file.is_file() and not grok_file.is_symlink():
        emit(f"unchanged {grok_file}")
    else:
        write_text(grok_file, updated if updated.endswith("\n") else updated + "\n", "grok-config")
PY
  )
  status=$?
  set -e
  if [[ "$status" -ne 0 ]]; then
    if [[ -n "$output" ]]; then
      printf '%s\n' "$output" >&2
    fi
    exit "$status"
  fi
  if [[ "$mode" == "doctor" ]]; then
    while IFS= read -r line; do
      [[ -n "$line" ]] || continue
      drift "$line"
    done <<< "$output"
  elif [[ -n "$output" ]]; then
    printf '%s\n' "$output"
  fi
}

claude_rule_clash() {
  local f g resolved
  [[ -n "$INST_PHYS" && -d "$HOME/.claude/rules" ]] || return 0
  for f in "$HOME/.claude/rules"/*; do
    if [[ -f "$f" || -L "$f" ]]; then
      resolved=$(real_file "$f")
      if [[ "$resolved" == "$INST_PHYS" ]]; then
        drift "double-load claude $HOME/.claude/CLAUDE.md $f"
      fi
    elif [[ -d "$f" && ! -L "$f" ]]; then
      for g in "$f"/*; do
        [[ -f "$g" || -L "$g" ]] || continue
        resolved=$(real_file "$g")
        if [[ "$resolved" == "$INST_PHYS" ]]; then
          drift "double-load claude $HOME/.claude/CLAUDE.md $g"
        fi
      done
    fi
  done
}

run_doctor() {
  local name grok_name grok_names=()
  problems=0
  printf 'doctor: home=%s\n' "$HOME"
  if [[ -z "$INST_PHYS" ]]; then
    drift "missing $INST_FILE"
  fi
  if [[ ${#names[@]} -gt 0 ]]; then
    for name in "${names[@]}"; do
      check_dir_link "$AGENTS_DIR/$name" "$SKILLS_PHYS/$name"
      check_dir_link "$CLAUDE_DIR/$name" "$SKILLS_PHYS/$name"
    done
  fi
  report_stale_skills "$AGENTS_DIR"
  report_stale_skills "$CLAUDE_DIR"
  if [[ -d "$SKILLS_PHYS/onu-review/agents" ]]; then
    check_agent_dir "$SKILLS_PHYS/onu-review/agents/claude" "$HOME/.claude/agents"
    check_agent_dir "$SKILLS_PHYS/onu-review/agents/cursor" "$HOME/.cursor/agents"
    report_stale_files "$HOME/.claude/agents" "$(cd "$SKILLS_PHYS/onu-review/agents/claude" && pwd -P)"
    report_stale_files "$HOME/.cursor/agents" "$(cd "$SKILLS_PHYS/onu-review/agents/cursor" && pwd -P)"
  fi
  if [[ -n "$INST_PHYS" ]]; then
    check_file_link "$HOME/.claude/CLAUDE.md" "$INST_PHYS"
  else
    if [[ -e "$HOME/.claude/CLAUDE.md" || -L "$HOME/.claude/CLAUDE.md" ]]; then
      drift "unmanaged $HOME/.claude/CLAUDE.md"
    else
      drift "missing $HOME/.claude/CLAUDE.md"
    fi
  fi
  report_codex_link "$HOME/.codex/AGENTS.md"
  if [[ -d "$HOME/.codex/agents" ]]; then
    for link in "$HOME/.codex/agents"/*; do
      report_codex_link "$link"
    done
  fi
  claude_rule_clash
  apply_settings
  for grok_name in AGENTS.md Agents.md AGENT.md CLAUDE.md Claude.md CLAUDE.local.md; do
    if [[ -e "$HOME/.grok/$grok_name" || -L "$HOME/.grok/$grok_name" ]]; then
      grok_names+=("$grok_name")
    fi
  done
  if [[ ${#grok_names[@]} -ge 2 ]]; then
    drift "double-load grok ${grok_names[*]}"
  fi
  note "cursor: paste User Rules in Customize → Rules. Cursor does not read ~/.claude/CLAUDE.md or a global file under ~/.agents. https://cursor.com/docs/context/rules"
  if [[ -n "$INST_PHYS" ]]; then
    note "cursor: source=$INST_PHYS"
    printf '%s\n' '----- User Rules -----'
    cat "$INST_PHYS"
    printf '%s\n' '----- end User Rules -----'
  fi
  note "cursor: ~/.cursor/permissions.json is an allowlist and is not written. https://cursor.com/docs/reference/permissions"
  note "cursor: CLI permissions are [permission].rules in ~/.grok/config.toml. The CLI reference does not document ~/.cursor/cli-config.json. https://cursor.com/docs/cli/reference/permissions"
  note "cursor: no hook and no ~/.cursor/mcp.json. Terminal UI subagents are ~/.grok/agents/ and are not linked. https://cursor.com/docs/hooks"
  note "claude: effortLevel in ~/.claude/settings.json is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2, and newer models. Run /effort high once for the model you use. https://code.claude.com/docs/en/model-config"
  note "grok: Agents Window and hosted Cloud Agents use account User Rules and project AGENTS.md. https://cursor.com/docs/context/rules"
  if [[ -n "${CLAUDE_CONFIG_DIR:-}" && "$CLAUDE_CONFIG_DIR" != "$HOME/.claude" ]]; then
    note "claude: CLAUDE_CONFIG_DIR is set. This install writes ~/.claude/."
  fi
  if [[ -n "${GROK_HOME:-}" && "$GROK_HOME" != "$HOME/.grok" ]]; then
    note "grok: GROK_HOME is set. This install writes ~/.grok/config.toml."
  fi
  printf 'doctor: problems=%s\n' "$problems"
  if [[ "$problems" -ne 0 ]]; then
    exit 1
  fi
  exit 0
}

names=()
for dir in "$SKILLS_DIR"/*/; do
  names+=("$(basename "$dir")")
done

if [[ "$mode" == "doctor" ]]; then
  run_doctor
fi

printf 'install: home=%s\n' "$HOME"
printf 'install: root=%s\n' "$ROOT_PHYS"

if [[ ${#names[@]} -gt 0 ]]; then
  for name in "${names[@]}"; do
    desired="$SKILLS_PHYS/$name"
    link_one "$AGENTS_DIR" "$name" "$desired" "agents"
    link_one "$CLAUDE_DIR" "$name" "$desired" "claude"
  done
fi

prune_stale "$AGENTS_DIR"
prune_stale "$CLAUDE_DIR"

AGENT_ROOT="$SKILLS_PHYS/onu-review/agents"
CLAUDE_AGENTS="$HOME/.claude/agents"
CURSOR_AGENTS="$HOME/.cursor/agents"
agent_pairs=()

link_agent_dir() {
  local src_dir=$1
  local dest_dir=$2
  local label=$3
  local tool=$4
  local src base desired
  [[ -d "$src_dir" ]] || return 0
  for src in "$src_dir"/*; do
    [[ -f "$src" ]] || continue
    base=$(basename "$src")
    desired=$(file_desired "$src")
    link_leaf "$dest_dir/$base" "$desired" "$label"
    agent_pairs+=("$tool|$dest_dir/$base|$desired")
  done
}

if [[ -d "$AGENT_ROOT" ]]; then
  link_agent_dir "$AGENT_ROOT/claude" "$CLAUDE_AGENTS" "claude-agent" "claude-agent"
  link_agent_dir "$AGENT_ROOT/cursor" "$CURSOR_AGENTS" "cursor-agent" "cursor-agent"
fi

prune_files() {
  local parent=$1
  local prefix=$2
  local link base target
  [[ -d "$parent" ]] || return 0
  for link in "$parent"/*; do
    [[ -L "$link" ]] || continue
    base=$(basename "$link")
    target=$(readlink "$link")
    if [[ "$target" == "$prefix/$base" && ! -e "$target" ]]; then
      rm "$link"
      printf 'removed stale %s\n' "$link"
    fi
  done
}

if [[ -d "$AGENT_ROOT" ]]; then
  prune_files "$CLAUDE_AGENTS" "$(cd "$AGENT_ROOT/claude" && pwd -P)"
  prune_files "$CURSOR_AGENTS" "$(cd "$AGENT_ROOT/cursor" && pwd -P)"
fi

link_leaf "$HOME/.claude/CLAUDE.md" "$INST_PHYS" "claude-md"
drop_codex_link "$HOME/.codex/AGENTS.md"
if [[ -d "$HOME/.codex/agents" ]]; then
  for link in "$HOME/.codex/agents"/*; do
    drop_codex_link "$link"
  done
fi
apply_settings

show_path() {
  local tool=$1
  local path=$2
  local resolved
  if [[ -L "$path" ]]; then
    resolved=$(physical_target "$path" "$(readlink "$path")")
  elif [[ -d "$path" ]]; then
    resolved=$(cd "$path" && pwd -P)
  else
    printf 'install: missing %s\n' "$path" >&2
    exit 1
  fi
  if [[ "$resolved" != "$SKILLS_PHYS/$(basename "$path")" ]]; then
    printf 'install: %s does not resolve to the repo skill (%s -> %s)\n' "$tool" "$path" "$resolved" >&2
    exit 1
  fi
  printf '%s %s -> %s\n' "$tool" "$path" "$resolved"
}

show_file() {
  local tool=$1
  local path=$2
  local expected=$3
  local raw
  if [[ ! -L "$path" ]]; then
    printf 'install: missing %s\n' "$path" >&2
    exit 1
  fi
  raw=$(readlink "$path")
  if [[ "$raw" != "$expected" ]]; then
    printf 'install: %s does not resolve (%s -> %s)\n' "$tool" "$path" "$raw" >&2
    exit 1
  fi
  printf '%s %s -> %s\n' "$tool" "$path" "$raw"
}

printf 'install: paths\n'
if [[ ${#names[@]} -gt 0 ]]; then
  for name in "${names[@]}"; do
    show_path "cursor" "$AGENTS_DIR/$name"
    show_path "claude" "$CLAUDE_DIR/$name"
  done
fi
if [[ ${#agent_pairs[@]} -gt 0 ]]; then
  for pair in "${agent_pairs[@]}"; do
    tool=${pair%%|*}
    rest=${pair#*|}
    path=${rest%%|*}
    expected=${rest#*|}
    show_file "$tool" "$path" "$expected"
  done
fi
show_file "claude-md" "$HOME/.claude/CLAUDE.md" "$INST_PHYS"
if [[ ! -f "$HOME/.claude/settings.json" || -L "$HOME/.claude/settings.json" ]]; then
  printf 'install: missing %s\n' "$HOME/.claude/settings.json" >&2
  exit 1
fi
if [[ ! -f "$HOME/.grok/config.toml" || -L "$HOME/.grok/config.toml" ]]; then
  printf 'install: missing %s\n' "$HOME/.grok/config.toml" >&2
  exit 1
fi
printf 'claude-settings %s\n' "$HOME/.claude/settings.json"
printf 'grok-permission %s\n' "$HOME/.grok/config.toml"
