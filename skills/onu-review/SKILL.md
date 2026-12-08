---
name: onu-review
description: "Review a code diff for correctness, security, and boundary bugs. Use for a manual review and for a scheduled headless review. Drop style-only notes. Report Important findings with file, line, a failure scenario, and evidence, or say when there are none."
compatibility: "Needs Python 3 and git. No network. Subagents are optional."
metadata:
  author: personal
  version: "1.0"
---

# Review a diff

Run this on a branch, a pull request diff, or a scheduled headless review. Do not ask a person anything mid-run. If a fact is missing, record the assumption and continue. If the change is too large, the gate script stops with a split request; that is the whole output.

There is no `model` field in this file. Model choice lives in the tool agent files and in [references/model-tiers.md](references/model-tiers.md).

## Order

Put [references/rubric.md](references/rubric.md) and the active rules ahead of the diff so the prefix can cache. Then follow [references/pipeline.md](references/pipeline.md).

## Language rubrics

If the gate packet lists `languages`, read each `rubric` before the diff. That file is the rubric for that language. Do not copy it into this skill. The packet's `verify` script is the mechanical check. The gate runs it. A skip means the tool is absent. Do not install it.

`.ts` and `.tsx` use onu-typescript. `.kt` and `.kts` use onu-kotlin.

1. `scripts/gate.py` collects the diff, drops generated and lock files, caps the size, plans lint, typecheck, and tests, and sets Quick, Standard, or Deep.
2. Triage from that packet. Do not reread the whole tree.
3. Build one context packet from the diff. Search with grep or glob, then read only the needed ranges.
4. Find. Quick is one correctness pass. Standard adds security and boundaries. Deep adds concurrency and uses `scripts/shuffle_diff.py` on the diff only. Each finding needs `file`, `line`, a concrete failure scenario, and evidence, or it is dropped.
5. Verify in a fresh context. Refute each finding. Run a test or command when one can decide it.
6. `scripts/filter_findings.py` dedupes, drops style, applies rules, drops repeats from earlier rounds, and keeps Important by default.
7. `scripts/report.py` prints the count first, says when there are no findings, and groups by bug type. Include the model, effort, and token total from the log.
8. `scripts/rounds.py` allows at most 3 rounds. Rounds after the first take `--delta`.

## Subagents

When the tool can spawn them, use `onu-review-find` and `onu-review-verify`. They return a short summary and the finding list, not file dumps. Spawn find passes in parallel. Verify starts from the finding list and the hunks, not from the find transcript.

## Single-model mode

If those subagents are not available, do the same passes yourself, in order, in this session. Write the finding list to the private store before verify, and do not treat the find notes as verify's context. Still run the gate, filter, and report scripts. Record the model and effort that actually ran. Do not invent a model id.

## Learning and storage

Per-repo learnings, eval cases, and logs go under `~/.local/share/onu-review/` (override with `ONU_REVIEW_HOME`). Do not commit them. Public global rules in `assets/global-rules.json` change only through a pull request. `scripts/promote_rule.py` writes a scrubbed candidate in the private store and does not edit the repo.

Label findings `fixed`, `wrong`, `intentional`, or `not_matter`. A `wrong` label needs a reason code. See [references/learnings-format.md](references/learnings-format.md) and [references/eval.md](references/eval.md).

## Tokens

Default to Quick. Use Deep only when the gate marks high risk. Inject at most the top 8 learnings, about 1 to 2 thousand tokens. `scripts/log_run.py` appends the token count for the stage.
