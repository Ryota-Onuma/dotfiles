# Pipeline

Scripts live next to this skill in `scripts/`. They do not call a model. The agent does the judgment steps and must not stop to ask a person.

## 0. Gate

`python3 scripts/gate.py --repo <dir> [--base <ref> --head <ref> | --diff <file>] [--dry-run]`

No model. The script:

- collects the unified diff
- drops lockfiles and generated paths (`dist/`, `build/`, `vendor/`, `generated/`, minified assets)
- counts changed lines and, above the cap (default 2000), exits 2 with a request to split the change
- lists lint, typecheck, and test commands it found, and runs them unless `--dry-run` is set
- when the diff has `.ts` or `.tsx`, lists the onu-typescript rubric and `verify-ts.sh`, and drops the generic `npm run lint`, `npm run typecheck`, and `npm run test` commands so those checks are not run twice. `.kt` and `.kts` list the onu-kotlin rubric and `verify-kotlin.sh`
- sets risk from paths and a depth: Quick, Standard, or Deep

High-risk path fragments include auth, session, payment, billing, migration, crypto, and permission checks. Docs and tests alone stay Quick.

## 1. Triage

Read the gate JSON only. Intent is one sentence. Depth stays at the gate's choice unless the diff is empty, in which case report no findings and stop.

## 2. Context

Start from the diff hunks in the packet. Narrow with search. Read line ranges, not whole files. Write one shared packet: intent, depth, file list, hunks, and the extra ranges. Do not paste that packet once per specialist.

## 3. Find

Parallel passes, each returning findings and a short summary:

- Quick: correctness and logic
- Standard: also security and boundaries
- Deep: also concurrency and data loss, and the diff fed to the passes is the output of `scripts/shuffle_diff.py` (rubric and rules stay in front, unshuffled)

A finding without `file`, `line`, a concrete failure scenario, and evidence is dropped. Style is not a finding.

## 4. Verify

New context. Input is the finding list plus the relevant hunks, not the find transcript. For each finding, try to refute it. Run a focused test or command when it can prove or kill the claim. Drop anything that does not survive.

## 5. Filter

`python3 scripts/filter_findings.py --findings <file> [--packet <gate.json>] [--rules <file>] [--prior <file>]`

Dedupe on file, line, and category. Drop style-only items. Apply learned rules. Drop fingerprints already reported in an earlier round of this review. Mark lines outside the diff as Pre-existing. The default output is Important only.

## 6. Report

`python3 scripts/report.py --findings <filtered.json> [--log <runs.jsonl>] [--activations <file>]`

The first line is the Important count. If it is zero, the report says there are no findings. The rest is grouped by bug type. The report names the model and effort recorded in the log, and any rule activated or deactivated since the previous run.

## 7. Re-review

`python3 scripts/rounds.py --review-id <id> [--delta]`

At most 3 rounds. Round 2 and round 3 require `--delta` and look only at what changed since the previous round.
