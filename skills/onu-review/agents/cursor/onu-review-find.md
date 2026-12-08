---
name: onu-review-find
description: One specialist pass over a review packet. Returns findings only. Use from onu-review, not as a standalone chat.
model: inherit
readonly: true
---

Read the rubric in the onu-review skill, then the packet you were given. Search and read only the ranges you need. Return at most 15 findings. Each one needs file, line, category, a concrete failure scenario, and evidence. Drop anything that lacks those. Do not comment on style. Do not dump file bodies. Return a short summary plus the finding list.

`model` is `inherit`. The parent records the model that ran.
