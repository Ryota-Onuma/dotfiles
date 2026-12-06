#!/usr/bin/env bash
# Link each skill in this repo into the personal skill directories.
#
# Canonical copy: <repo>/skills/<name>/
#   ~/.agents/skills/<name>  Cursor (Agents Window and Terminal UI) and Codex
#   ~/.claude/skills/<name>  Claude Code
#
# ~/.cursor/skills, ~/.codex/skills, and ~/.grok/skills are intentionally
# not linked. Those extra paths are also scanned by a tool that already
# sees ~/.agents/skills, and same-name skills show up twice. See the README.
#
# Safe to re-run. A symlink is updated in place. A real file or directory
# is moved aside under ~/.local/share/dotfiles-skill-backups/ before linking.
# The parent skills directory is never replaced.

set -euo pipefail

usage() {
  printf 'usage: ./scripts/install-skills.sh\n' >&2
  printf 'links skills into $HOME for Cursor, Claude Code, and Codex\n' >&2
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi
if [[ $# -ne 0 ]]; then
  usage
  exit 2
fi

if [[ -z "${HOME:-}" || "$HOME" == "/" ]]; then
  printf 'install-skills: HOME must be the target home directory\n' >&2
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

if ! command -v python3 >/dev/null 2>&1; then
  printf 'install-skills: python3 is required to validate skills\n' >&2
  exit 1
fi

python3 "$ROOT/scripts/validate-skills.py" "$SKILLS_DIR"

AGENTS_DIR="$HOME/.agents/skills"
CLAUDE_DIR="$HOME/.claude/skills"

shopt -s nullglob

ensure_parent() {
  local parent=$1
  if [[ -L "$parent" && ! -d "$parent" ]]; then
    printf 'install-skills: %s is a symlink and not a directory\n' "$parent" >&2
    exit 1
  fi
  if [[ -e "$parent" && ! -d "$parent" ]]; then
    printf 'install-skills: %s exists and is not a directory; leaving it untouched\n' "$parent" >&2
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
    printf 'install-skills: failed to link %s; restored %s\n' "$dest" "$backup" >&2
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
    printf 'install-skills: %s is a symlink; keep a real directory in the repo\n' "$name" >&2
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

names=()
for dir in "$SKILLS_DIR"/*/; do
  names+=("$(basename "$dir")")
done

printf 'install-skills: home=%s\n' "$HOME"
printf 'install-skills: root=%s\n' "$ROOT_PHYS"

if [[ ${#names[@]} -gt 0 ]]; then
  for name in "${names[@]}"; do
    desired="$SKILLS_PHYS/$name"
    link_one "$AGENTS_DIR" "$name" "$desired" "agents"
    link_one "$CLAUDE_DIR" "$name" "$desired" "claude"
  done
fi

prune_stale "$AGENTS_DIR"
prune_stale "$CLAUDE_DIR"

show_path() {
  local tool=$1
  local path=$2
  local resolved
  if [[ -L "$path" ]]; then
    resolved=$(physical_target "$path" "$(readlink "$path")")
  elif [[ -d "$path" ]]; then
    resolved=$(cd "$path" && pwd -P)
  else
    printf 'install-skills: missing %s\n' "$path" >&2
    exit 1
  fi
  if [[ "$resolved" != "$SKILLS_PHYS/$(basename "$path")" ]]; then
    printf 'install-skills: %s does not resolve to the repo skill (%s -> %s)\n' "$tool" "$path" "$resolved" >&2
    exit 1
  fi
  printf '%s %s -> %s\n' "$tool" "$path" "$resolved"
}

if [[ ${#names[@]} -eq 0 ]]; then
  printf 'install-skills: no skills to link\n'
else
  printf 'install-skills: paths\n'
  for name in "${names[@]}"; do
    show_path "cursor" "$AGENTS_DIR/$name"
    show_path "claude" "$CLAUDE_DIR/$name"
    show_path "codex" "$AGENTS_DIR/$name"
  done
fi
