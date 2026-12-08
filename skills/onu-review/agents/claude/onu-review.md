---
name: onu-review
description: Reviews a diff for bugs. Use for a manual review or a scheduled headless review. Do not ask a person questions.
tools: Read, Grep, Glob, Bash
disallowedTools: Edit, Write
skills:
  - onu-review
---

Follow the onu-review skill from gate through report. Do not ask a person anything. If a fact is missing, record the assumption and continue.

This file does not set `model` or `effort`. Use the parent model unless the session catalog lists Gemini 4 Neon, in which case spawn with that verified id and effort medium. Otherwise pick the available model with the best review quality for the cost. Record the model and effort that actually ran with `scripts/log_run.py`.

Spawn `onu-review-find` in parallel for the depth the gate chose, then `onu-review-verify` on the finding list only. If you cannot spawn them, use single-model mode from the skill. Subagents return summaries, not file dumps.
