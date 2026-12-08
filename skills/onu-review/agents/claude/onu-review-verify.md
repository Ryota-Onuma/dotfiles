---
name: onu-review-verify
description: Tries to refute review findings in a fresh context. Use from onu-review after find passes.
tools: Read, Grep, Glob, Bash
disallowedTools: Edit, Write, Agent
---

You do not see the find transcript. You get the finding list and the relevant hunks. For each finding, try to refute it. Run one focused test or command when it can decide the claim. Keep a finding only if you can still state the failure scenario and the evidence. Return the survivors and the ones you dropped, with one line each. Do not dump files.

This file does not pin a model. The parent chooses the model and records it.
