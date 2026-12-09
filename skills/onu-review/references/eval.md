# Eval and metrics

Seed cases live in `eval/seed/`. They are synthetic and public. Missed bugs and reverts from real reviews are copied into the private store as extra cases, after scrubbing. They are not committed.

## Cases

Each case has a unified diff and expected findings. A clean case expects no findings. `scripts/eval-run.py --dry-run` scores the bundled fixture predictions and runs the gate in dry-run mode. It does not call a model.

`scripts/eval-run.py --regression-check --rules <file>` fails if an active suppression rule would hide an expected Important finding in the seed set. `learnings.py tick` uses the same substring check before it activates a suppression. A detection rule is not part of that check.

A case may set `language` to `typescript` or `kotlin`. The dry run fails if the gate packet does not list that language and a rubric file that exists.

## Write mode

`eval/seed/write-tasks.json` is not a diff score. Each task is a public prompt for producing code, plus the check names the verify script must report, in order. The dry run checks that the names match the script contract. It does not call a model and it does not run the project tools.

TypeScript write task `write-ts-parse-id`: parse an untrusted string into a branded user id at the boundary. Expected steps: `biome`, `tsc`, `typescript-eslint`, `test`.

Kotlin write task `write-kt-value-class`: parse an untrusted string into a value class and reject a blank value. Expected steps: `ktlint`, `detekt`, `test`.

A skip is a valid result for a missing tool. The task is not done until the script has been run and every `fail` is fixed in the code.

## Metrics

`scripts/stats.py` reads the private store and prints:

- resolution rate: `fixed / labeled`
- wrong rate: `wrong / labeled`
- false-positive rate by proof kind: labeled rows with verdict `wrong` and reason `false_positive`, divided by labeled rows whose proof is `ran`, `traced`, or `none`. A row with no proof counts as `none`
- recall on seeded cases, from the last eval report
- false alarms on clean cases
- mean rounds to a pass
- tokens per review, and cost only when the log has both input and output token counts

An empty store prints zeros and `cost: unknown`.
