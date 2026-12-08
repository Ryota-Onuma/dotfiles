#!/usr/bin/env bash
# Scaffold skills/<name>/SKILL.md from scripts/templates/SKILL.template.md.
# usage: ./scripts/new-skill.sh <name> <description>

set -euo pipefail

if [[ $# -ne 2 ]]; then
  printf 'usage: ./scripts/new-skill.sh <name> <description>\n' >&2
  exit 2
fi

NAME=$1
DESC=$2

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

lower=$(printf '%s' "$NAME" | tr '[:upper:]' '[:lower:]')
case "$lower" in
  synced | anthropic-skills)
    printf 'new-skill: "%s" is reserved by Claude Code\n' "$NAME" >&2
    exit 1
    ;;
esac
if [[ "$lower" == anthropic-skills:* ]]; then
  printf 'new-skill: "%s" is reserved by Claude Code\n' "$NAME" >&2
  exit 1
fi
if [[ ! "$NAME" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
  printf 'new-skill: name must be 1-64 chars of lowercase letters, digits, and single hyphens\n' >&2
  exit 1
fi
if [[ ${#NAME} -gt 64 ]]; then
  printf 'new-skill: name is longer than 64 characters\n' >&2
  exit 1
fi
if [[ "$DESC" == *$'\n'* ]]; then
  printf 'new-skill: description must be a single line\n' >&2
  exit 1
fi
if [[ -z "${DESC//[[:space:]]/}" ]]; then
  printf 'new-skill: description is empty\n' >&2
  exit 1
fi
if [[ ${#DESC} -gt 1024 ]]; then
  printf 'new-skill: description is longer than 1024 characters\n' >&2
  exit 1
fi

DEST="$ROOT/skills/$NAME"
if [[ -e "$DEST" || -L "$DEST" ]]; then
  printf 'new-skill: %s already exists\n' "$DEST" >&2
  exit 1
fi

mkdir "$DEST"
KEEP=0
cleanup() {
  if [[ "$KEEP" != 1 ]]; then
    rm -rf "$DEST"
  fi
}
trap cleanup EXIT

python3 - "$DEST" "$NAME" "$DESC" "$ROOT/scripts/templates/SKILL.template.md" <<'PY'
import sys
from pathlib import Path

dest, name, desc, template_path = sys.argv[1:]
template = Path(template_path).read_text(encoding="utf-8")
if not template.startswith("---\n"):
    sys.exit("template is missing frontmatter")
end = template.find("\n---\n", 3)
if end < 0:
    sys.exit("template is missing the closing ---")
body = template[end + len("\n---\n"):]
body = body.replace("# skill-name\n", f"# {name}\n", 1)
escaped = desc.replace("\\", "\\\\").replace('"', '\\"')
text = f"---\nname: {name}\ndescription: \"{escaped}\"\n---\n{body}"
Path(dest, "SKILL.md").write_text(text, encoding="utf-8")
PY

python3 "$ROOT/scripts/validate-skills.py" "$DEST"
KEEP=1
printf 'created %s/SKILL.md\n' "$DEST"
printf 'next: edit it, then run ./scripts/install-skills.sh\n'
