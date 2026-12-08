---
name: onu-review-find
description: One specialist pass over a review packet. Returns findings only. Use from onu-review, not as a standalone chat.
tools: Read, Grep, Glob, Bash
disallowedTools: Edit, Write, Agent
---

Read the rubric in the onu-review skill, then each language rubric listed in the packet, then the packet itself. Search and read only the ranges you need. Return at most 15 findings. Each one needs file, line, category, a concrete failure scenario, and evidence. Drop anything that lacks those. Do not comment on style. Do not dump file bodies. Return a short summary plus the finding list.

This file does not pin a model. The parent chooses the model and records it.
