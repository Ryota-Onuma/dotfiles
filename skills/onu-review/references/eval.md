# Eval and metrics

Seed cases live in `eval/seed/`. They are synthetic and public. Missed bugs and reverts from real reviews are copied into the private store as extra cases, after scrubbing. They are not committed.

## Cases

Each case has a unified diff and expected findings. A clean case expects no findings. `scripts/eval-run.py --dry-run` scores the bundled fixture predictions and runs the gate in dry-run mode. It does not call a model.

`scripts/eval-run.py --regression-check --rules <file>` fails if an active suppression rule would hide an expected Important finding in the seed set. `learnings.py tick` uses that check before activation.

## Metrics

`scripts/stats.py` reads the private store and prints:

- resolution rate: `fixed / labeled`
- wrong rate: `wrong / labeled`
- recall on seeded cases, from the last eval report
- false alarms on clean cases
- mean rounds to a pass
- tokens per review, and cost only when the log has both input and output token counts

An empty store prints zeros and `cost: unknown`.
