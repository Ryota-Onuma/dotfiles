#!/usr/bin/env python3
"""Validate skill folders against the Agent Skills specification.

Checks each direct child of a skills directory. The portable frontmatter
fields are name, description, license, compatibility, metadata, and
allowed-tools. Unknown keys are errors, matching the skills-ref reference
library. The parser covers the YAML subset these skills actually use:
mappings, one level of nesting, quoted scalars, and block scalars.
"""

from __future__ import annotations

import subprocess
import sys
import unicodedata
from pathlib import Path

MAX_NAME_LENGTH = 64
MAX_DESCRIPTION_LENGTH = 1024
MAX_COMPATIBILITY_LENGTH = 500

ALLOWED_FIELDS = {
    "name",
    "description",
    "license",
    "compatibility",
    "metadata",
    "allowed-tools",
}


class FrontmatterError(Exception):
    pass


def indent_of(line: str) -> int:
    if "\t" in line[: len(line) - len(line.lstrip(" \t"))]:
        raise FrontmatterError("tabs are not allowed in frontmatter")
    return len(line) - len(line.lstrip(" "))


def parse_scalar(raw: str) -> str:
    if raw[:1] not in {'"', "'"}:
        return raw
    quote = raw[0]
    chars: list[str] = []
    index = 1
    while index < len(raw):
        char = raw[index]
        if quote == '"' and char == "\\":
            if index + 1 >= len(raw):
                raise FrontmatterError("trailing backslash in a double-quoted string")
            chars.append({"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\"}.get(raw[index + 1], raw[index + 1]))
            index += 2
            continue
        if quote == "'" and char == "'" and index + 1 < len(raw) and raw[index + 1] == "'":
            chars.append("'")
            index += 2
            continue
        if char == quote:
            if index != len(raw) - 1:
                raise FrontmatterError("trailing characters after a quoted string")
            return "".join(chars)
        chars.append(char)
        index += 1
    raise FrontmatterError("unterminated quoted string")


def join_block(style: str, lines: list[str]) -> str:
    if not lines:
        return ""
    indents = [indent_of(line) for line in lines if line.strip()]
    margin = min(indents) if indents else 0
    stripped = [line[margin:] if line.strip() else "" for line in lines]
    while stripped and stripped[-1] == "":
        stripped.pop()
    if style.startswith(">"):
        text = " ".join(part.strip() for part in stripped if part.strip())
    else:
        text = "\n".join(stripped)
    if style.endswith("-"):
        return text
    if text:
        return text + "\n"
    return text


def parse_mapping(lines: list[str], index: int, indent: int) -> tuple[dict, int]:
    mapping: dict = {}
    while index < len(lines):
        line = lines[index]
        if line.strip() == "" or line.lstrip().startswith("#"):
            index += 1
            continue
        current = indent_of(line)
        if current < indent:
            break
        if current > indent:
            raise FrontmatterError(f"unexpected indent: {line.strip()}")
        if ":" not in line:
            raise FrontmatterError(f"expected key: value, got {line.strip()}")
        key, _, rest = line.strip().partition(":")
        key = key.strip()
        rest = rest.strip()
        if not key or " " in key:
            raise FrontmatterError(f"invalid key: {key!r}")
        if key in mapping:
            raise FrontmatterError(f"duplicate key: {key}")
        if rest in {">", ">-", "|", "|-"}:
            index += 1
            block: list[str] = []
            while index < len(lines):
                nxt = lines[index]
                if nxt.strip() and indent_of(nxt) <= current:
                    break
                block.append(nxt)
                index += 1
            mapping[key] = join_block(rest, block)
            continue
        if rest == "":
            index += 1
            while index < len(lines) and (
                not lines[index].strip() or lines[index].lstrip().startswith("#")
            ):
                index += 1
            if index >= len(lines) or indent_of(lines[index]) <= current:
                raise FrontmatterError(f"{key} needs a nested mapping or a block scalar")
            nested_indent = indent_of(lines[index])
            mapping[key], index = parse_mapping(lines, index, nested_indent)
            continue
        mapping[key] = parse_scalar(rest)
        index += 1
    return mapping, index


def parse_frontmatter(text: str) -> dict:
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        raise FrontmatterError("SKILL.md must start with ---")
    end = None
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            end = i
            break
    if end is None:
        raise FrontmatterError("frontmatter is missing its closing ---")
    block = lines[1:end]
    metadata, index = parse_mapping(block, 0, 0)
    leftover = next((line for line in block[index:] if line.strip()), "")
    if leftover:
        raise FrontmatterError(f"could not parse frontmatter near {leftover.strip()}")
    return metadata


def validate_name(name: object, skill_dir: Path) -> list[str]:
    errors: list[str] = []
    if not isinstance(name, str) or not name.strip():
        return ["Field 'name' must be a non-empty string"]
    normalized = unicodedata.normalize("NFKC", name.strip())
    if len(normalized) > MAX_NAME_LENGTH:
        errors.append(
            f"Skill name '{normalized}' exceeds {MAX_NAME_LENGTH} characters ({len(normalized)})"
        )
    if normalized != normalized.lower():
        errors.append(f"Skill name '{normalized}' must be lowercase")
    if normalized.startswith("-") or normalized.endswith("-"):
        errors.append("Skill name cannot start or end with a hyphen")
    if "--" in normalized:
        errors.append("Skill name cannot contain consecutive hyphens")
    if not all(char.isalnum() or char == "-" for char in normalized):
        errors.append(
            f"Skill name '{normalized}' contains invalid characters. "
            "Only letters, digits, and hyphens are allowed."
        )
    dir_name = unicodedata.normalize("NFKC", skill_dir.name)
    if dir_name != normalized:
        errors.append(f"Directory name '{skill_dir.name}' must match skill name '{normalized}'")
    return errors


def validate_metadata(metadata: dict, skill_dir: Path) -> list[str]:
    errors: list[str] = []
    extra = sorted(set(metadata) - ALLOWED_FIELDS)
    if extra:
        errors.append(
            "Unexpected fields in frontmatter: "
            + ", ".join(extra)
            + f". Only {sorted(ALLOWED_FIELDS)} are allowed."
        )
    if "name" not in metadata:
        errors.append("Missing required field in frontmatter: name")
    else:
        errors.extend(validate_name(metadata["name"], skill_dir))
    if "description" not in metadata:
        errors.append("Missing required field in frontmatter: description")
    elif not isinstance(metadata["description"], str) or not metadata["description"].strip():
        errors.append("Field 'description' must be a non-empty string")
    elif len(metadata["description"]) > MAX_DESCRIPTION_LENGTH:
        errors.append(
            f"Description exceeds {MAX_DESCRIPTION_LENGTH} characters "
            f"({len(metadata['description'])})"
        )
    if "compatibility" in metadata:
        compatibility = metadata["compatibility"]
        if not isinstance(compatibility, str):
            errors.append("Field 'compatibility' must be a string")
        elif not compatibility.strip() or len(compatibility) > MAX_COMPATIBILITY_LENGTH:
            errors.append(
                f"Field 'compatibility' must be 1-{MAX_COMPATIBILITY_LENGTH} characters"
            )
    if "license" in metadata and not isinstance(metadata["license"], str):
        errors.append("Field 'license' must be a string")
    if "allowed-tools" in metadata and not isinstance(metadata["allowed-tools"], str):
        errors.append("Field 'allowed-tools' must be a space-separated string")
    if "metadata" in metadata:
        nested = metadata["metadata"]
        if not isinstance(nested, dict):
            errors.append("Field 'metadata' must be a map of strings")
        else:
            for key, value in nested.items():
                if not isinstance(key, str) or not isinstance(value, str):
                    errors.append("Field 'metadata' must be a map from strings to strings")
                    break
    return errors


def validate_skill(skill_dir: Path) -> list[str]:
    skill_md = skill_dir / "SKILL.md"
    if not skill_md.is_file():
        return ["Missing required file: SKILL.md"]
    try:
        metadata = parse_frontmatter(skill_md.read_text(encoding="utf-8-sig"))
    except FrontmatterError as exc:
        return [str(exc)]
    return validate_metadata(metadata, skill_dir)


def iter_skills(root: Path) -> list[Path]:
    if not root.is_dir():
        raise SystemExit(f"skills directory does not exist: {root}")
    skills = sorted(path for path in root.iterdir() if path.is_dir() and not path.name.startswith("."))
    unexpected = sorted(
        path.name for path in root.iterdir() if not path.is_dir() and not path.name.startswith(".")
    )
    if unexpected:
        raise SystemExit(f"unexpected files in {root}: {', '.join(unexpected)}")
    return skills


def report(skill: Path) -> bool:
    errors = validate_skill(skill)
    if errors:
        for error in errors:
            print(f"{skill.name}: {error}", file=sys.stderr)
        return False
    print(f"ok {skill.name}")
    return True


def scrub(skill: Path) -> bool:
    script = skill / "scripts" / "scrub-check.py"
    if not script.is_file():
        script = skill.parent / "onu-review" / "scripts" / "scrub-check.py"
    if not script.is_file():
        return True
    completed = subprocess.run([sys.executable, str(script), str(skill)], check=False)
    return completed.returncode == 0


def main(argv: list[str]) -> int:
    script_root = Path(__file__).resolve().parent.parent
    root = Path(argv[1]).resolve() if len(argv) > 1 else script_root / "skills"
    if len(argv) > 2:
        print("usage: validate-skills.py [skills-dir|skill-dir]", file=sys.stderr)
        return 2
    if (root / "SKILL.md").is_file():
        return 0 if report(root) and scrub(root) else 1
    failed = False
    skills = iter_skills(root)
    if not skills:
        print(f"ok {root} (no skills)")
        return 0
    for skill in skills:
        if not report(skill) or not scrub(skill):
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
