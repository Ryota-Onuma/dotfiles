# Rubric

This file is stable on purpose. Put it, then the active rules, before the diff so a repeated prefix can be cached. Do not rewrite it per run.

## What counts

Report a bug that can fail, corrupt data, skip a check, or cross a trust boundary on a realistic input. Name the input and the wrong result.

## What does not count

- Formatting, naming, comments, and preferences
- A suggestion with no failure
- A pre-existing issue the diff does not touch or make reachable
- The same defect already reported in an earlier round of this review

## Severity

- Important: a user, caller, or attacker can hit the failure, or data can be lost or leaked
- Nit: a real defect with a narrow or unlikely trigger. Hidden unless the caller asks for everything
- Pre-existing: the line is outside this diff. Hidden by default

## Evidence

Each finding has:

- `file` and `line` in the new file
- `category`: correctness, security, boundary, data-loss, validation, leak, concurrency, or other
- `scenario`: the input and the wrong outcome, in one or two sentences
- `evidence`: the specific expression or missing check
- `proof`, as defined below

If file, line, scenario, or evidence is missing, drop the finding. Do not upgrade a guess to Important.

## Proof

`proof` has one of two shapes.

- `ran`: `kind` is `ran`. `command` is what was executed. `output` is what came back. Both are non-empty.
- `traced`: `kind` is `traced`. `ref` is `file:line` for a line that shows the failure.

A finding with neither shape is not Important. The filter turns that severity into Nit.

## One cause

Findings that share `pattern` are one defect. Keep a single finding. `locations` lists every file and line. `pattern` is also the exact string the filter searches for on added lines, so use a fragment from the buggy expression when other copies should be attached.

## Tests

Do not file a note that only asks for more tests. A finding about a test is allowed when `missed` names a concrete bug the current test would still pass. A test path, or `focus` set to `test`, with no `missed` value is dropped. One such bug is an assertion whose expected value is produced by calling the same function the test claims to check.

## Categories that cannot be suppressed

security, data-loss, validation, and leak. A learned rule must not hide them.

## Language rubrics

The gate packet may list a language rubric. Apply it only when you can name an input and a wrong result. A missed preference with no failure is still not a finding.

## Tone

State the failure. Do not add praise, recap the whole change, or list style nits to look thorough.
