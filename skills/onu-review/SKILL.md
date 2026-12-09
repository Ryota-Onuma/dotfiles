---
name: onu-review
description: "Review a code diff for correctness, security, and boundary bugs. Use for a manual review and for a scheduled headless review. Drop style-only notes. Report Important findings with file, line, a failure scenario, evidence, and proof, or say when there are none."
compatibility: "Needs Python 3 and git. No network. Subagents are optional."
metadata:
  author: personal
  version: "1.0"
---

# Review a diff

Run this on a branch, a pull request diff, or a scheduled headless review. Do not ask a person anything mid-run. If a fact is missing, record the assumption and continue. If the change is too large, the gate script stops with a split request; that is the whole output.

There is no `model` field in this file. Model choice lives in the tool agent files and in [references/model-tiers.md](references/model-tiers.md).

## Procedure

[references/pipeline.md](references/pipeline.md) is the only copy of the procedure. Follow it from the gate through re-review. Put [references/rubric.md](references/rubric.md) and the active rules ahead of the diff so the prefix can cache.

## Subagents

When the tool can spawn them, use `onu-review-find` and `onu-review-verify`. They return a short summary and the finding list, not file dumps. Spawn find passes in parallel. Verify starts from the finding list and the hunks, not from the find transcript. When the gate depth is Deep, start verify on a model from a different vendor than find, chosen at spawn from the models the session can run. [references/model-tiers.md](references/model-tiers.md) is that choice. Do not write the id into an agent file.

## Single-model mode

If those subagents are not available, do the same passes yourself, in order, in this session. Write the finding list to the private store before verify, and do not treat the find notes as verify's context. Still run the gate, filter, and report scripts. Record the model and effort that actually ran. Do not invent a model id. When the depth is Deep, record that this session could not put verify on another vendor.

## Learning and storage

Per-repo learnings, eval cases, and logs go under `~/.local/share/onu-review/` (override with `ONU_REVIEW_HOME`). Do not commit them. Public global rules in `assets/global-rules.json` change only through a pull request. `scripts/promote_rule.py` writes a scrubbed candidate in the private store and does not edit the repo.

Label findings `fixed`, `wrong`, `intentional`, or `not_matter`. A `wrong` label needs a reason code. See [references/learnings-format.md](references/learnings-format.md) and [references/eval.md](references/eval.md).

## Tokens

Default to Quick. Use Deep only when the gate marks high risk. Inject at most the top 8 learnings, about 1 to 2 thousand tokens. `scripts/log_run.py` appends the token count for the stage.
