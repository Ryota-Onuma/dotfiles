#!/usr/bin/env bash
# Link this repo into $HOME.
#
# skills/<name>/
#   ~/.agents/skills/<name>   Cursor and Codex
#   ~/.claude/skills/<name>   Claude Code
# skills/onu-review/agents/
#   ~/.claude/agents/   ~/.cursor/agents/   ~/.codex/agents/
# agents/core/AGENTS.md
#   ~/.claude/CLAUDE.md
#   ~/.codex/AGENTS.md
#
# ~/.cursor/skills, ~/.codex/skills, and ~/.grok/skills are not linked.
# A tool that already reads ~/.agents/skills would list the same skill twice.
# Cursor User Rules and Grok Build account rules are not files on disk.
# Terminal UI global rules live in ~/.grok/, and the docs do not name one
# file, so this script does not add one.
#
# A second run leaves a matching symlink unchanged. A real file or directory
# is moved under ~/.local/share/dotfiles-skill-backups/ before linking.
# Parent directories are never replaced.
#
# ./scripts/install.sh doctor prints drift and changes nothing.

set -euo pipefail

usage() {
  printf 'usage: ./scripts/install.sh [doctor]\n' >&2
  printf 'links skills, onu-review agents, and agents/core/AGENTS.md into $HOME\n' >&2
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
INST_PHYS=""
if [[ -f "$INST_FILE" && ! -L "$INST_FILE" ]]; then
  INST_PHYS="$(cd "$(dirname "$INST_FILE")" && pwd -P)/$(basename "$INST_FILE")"
fi
if [[ "$mode" == "install" ]]; then
  if [[ -z "$INST_PHYS" ]]; then
    printf 'install: missing %s\n' "$INST_FILE" >&2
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

check_agent_dir() {
  local src_dir=$1 dest_dir=$2 src base
  [[ -d "$src_dir" ]] || return 0
  for src in "$src_dir"/*; do
    [[ -f "$src" ]] || continue
    base=$(basename "$src")
    check_file_link "$dest_dir/$base" "$(file_desired "$src")"
  done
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
  local name override grok_name grok_names=()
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
    check_agent_dir "$SKILLS_PHYS/onu-review/agents/codex" "$HOME/.codex/agents"
    report_stale_files "$HOME/.claude/agents" "$(cd "$SKILLS_PHYS/onu-review/agents/claude" && pwd -P)"
    report_stale_files "$HOME/.cursor/agents" "$(cd "$SKILLS_PHYS/onu-review/agents/cursor" && pwd -P)"
    report_stale_files "$HOME/.codex/agents" "$(cd "$SKILLS_PHYS/onu-review/agents/codex" && pwd -P)"
  fi
  if [[ -n "$INST_PHYS" ]]; then
    check_file_link "$HOME/.claude/CLAUDE.md" "$INST_PHYS"
    check_file_link "$HOME/.codex/AGENTS.md" "$INST_PHYS"
  else
    if [[ -e "$HOME/.claude/CLAUDE.md" || -L "$HOME/.claude/CLAUDE.md" ]]; then
      drift "unmanaged $HOME/.claude/CLAUDE.md"
    else
      drift "missing $HOME/.claude/CLAUDE.md"
    fi
    if [[ -e "$HOME/.codex/AGENTS.md" || -L "$HOME/.codex/AGENTS.md" ]]; then
      drift "unmanaged $HOME/.codex/AGENTS.md"
    else
      drift "missing $HOME/.codex/AGENTS.md"
    fi
  fi
  claude_rule_clash
  override="$HOME/.codex/AGENTS.override.md"
  if [[ -f "$override" && -s "$override" ]]; then
    drift "shadow $override hides $HOME/.codex/AGENTS.md"
  fi
  for grok_name in AGENTS.md Agents.md AGENT.md CLAUDE.md Claude.md CLAUDE.local.md; do
    if [[ -e "$HOME/.grok/$grok_name" || -L "$HOME/.grok/$grok_name" ]]; then
      grok_names+=("$grok_name")
    fi
  done
  if [[ ${#grok_names[@]} -ge 2 ]]; then
    drift "double-load grok ${grok_names[*]}"
  fi
  note "cursor: paste User Rules in Customize. Cursor does not read ~/.claude/CLAUDE.md or a global file under ~/.agents."
  note "grok: Agents Window and hosted Cloud Agents use account User Rules and project AGENTS.md. Terminal UI global rules are in ~/.grok/ and the docs do not name one file."
  if [[ -n "${CODEX_HOME:-}" && "$CODEX_HOME" != "$HOME/.codex" ]]; then
    note "codex: CODEX_HOME is set. This install links ~/.codex/AGENTS.md."
  fi
  if [[ -n "${CLAUDE_CONFIG_DIR:-}" && "$CLAUDE_CONFIG_DIR" != "$HOME/.claude" ]]; then
    note "claude: CLAUDE_CONFIG_DIR is set. This install links ~/.claude/CLAUDE.md."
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
CODEX_AGENTS="$HOME/.codex/agents"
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
  link_agent_dir "$AGENT_ROOT/codex" "$CODEX_AGENTS" "codex-agent" "codex-agent"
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
  prune_files "$CODEX_AGENTS" "$(cd "$AGENT_ROOT/codex" && pwd -P)"
fi

link_leaf "$HOME/.claude/CLAUDE.md" "$INST_PHYS" "claude-md"
link_leaf "$HOME/.codex/AGENTS.md" "$INST_PHYS" "codex-md"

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
    show_path "codex" "$AGENTS_DIR/$name"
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
show_file "codex-md" "$HOME/.codex/AGENTS.md" "$INST_PHYS"
