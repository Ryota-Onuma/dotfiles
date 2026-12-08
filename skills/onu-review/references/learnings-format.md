# Learnings

Private store, per repo: `$ONU_REVIEW_HOME/<repo-id>/` or `~/.local/share/onu-review/<repo-id>/`. `<repo-id>` is a hash of the git remote, or of the directory name when there is no remote. Do not put the store in the repo.

## `learnings.jsonl`

One JSON object per line:

| Field | Meaning |
| --- | --- |
| `id` | Unique id |
| `date` | `YYYY-MM-DD` |
| `scope` | `repo` or `global` |
| `lang` | Language or `any` |
| `category` | Same enum as a finding |
| `severity` | `Important`, `Nit`, or `Pre-existing` |
| `pattern` | Short abstract description, with no paths, names, or secrets |
| `verdict` | `fixed`, `wrong`, `intentional`, or `not_matter` |
| `reason` | Required when verdict is `wrong`: `false_positive`, `misunderstood`, `already_handled`, `out_of_diff`, `duplicate`, or `other` |
| `model` | Model id that actually ran |
| `effort` | Effort that actually ran |
| `tokens` | Tokens charged to that finding's review, if known |
| `evidence_count` | How many times this pattern has been seen |
| `last_confirmed` | `YYYY-MM-DD` |

`scripts/learnings.py add` appends a row and refreshes `evidence_count`.

## Rules

`scripts/learnings.py tick` maintains `rules.json` and appends every change to `activation-log.jsonl`.

- A pattern seen 3 or more times becomes a candidate.
- A detection candidate (mostly `fixed`) is activated only when the seed eval shows no regression.
- A suppression candidate (mostly `wrong`, `intentional`, or `not_matter`) stays inactive unless `human-signals.jsonl` has a matching pattern from `pr-comment`, `reaction`, or `label`. The agent's own verdict is not enough.
- `security`, `data-loss`, `validation`, and `leak` are never suppressible.
- Active rules expire 90 days after `last_confirmed`.
- At most 40 rules stay active. Similar rules (token overlap at least 0.8) merge.
- A pattern fixed 5 or more times is listed as a lint or test candidate. The script does not add the lint.

`scripts/promote_rule.py` writes an abstract global candidate into the private store after `scrub-check.py` accepts it. It does not edit `assets/global-rules.json`. Promoting that file is a pull request.

## Human signals

`scripts/learnings.py signal --source pr-comment|reaction|label --pattern "..."`

The source must be one of those three. There is no `agent` source.
