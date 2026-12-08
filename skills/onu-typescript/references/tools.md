# Tools

Checked 2026-12-08. Do not introduce a tool or a library the project does not already use.

## Checker

`scripts/verify-ts.sh` runs only what it finds, in this order: Biome check, `tsc --noEmit`, typescript-eslint, then the `test` script. A missing binary or a missing config is `skip`. The script never installs and never runs `npx`. It only looks at the project root.

## tsconfig

The Total TypeScript cheat sheet's strictness set is `strict`, `noUncheckedIndexedAccess`, and `noImplicitOverride`. `strict` does not include `noUncheckedIndexedAccess`, so `arr[i]` stays typed as `T` unless that flag is on. The same page tells you not to add `noImplicitReturns`, `noUnusedLocals`, `noUnusedParameters`, or `noFallthroughCasesInSwitch` by default.

Follow the project's existing config. Create a config only when the task asks for one.

## Lint

`recommended` enables `no-explicit-any`. `recommended-type-checked` enables the `no-unsafe-*` rules named in the review rubric. They are separate configs. The getting-started guide extends both, and sets `parserOptions.projectService` for the typed rules. `strict-boolean-expressions` is in neither `recommended` nor `strict-type-checked`. Its nullable-boolean default is the case worth a finding. Do not enable a config as part of a feature change.

Biome `noExcessiveCognitiveComplexity` exists (diagnostic `lint/complexity/noExcessiveCognitiveComplexity`). It is not a recommended rule. Default max is 15. `biome check` enforces it only when the project config turns it on.

## Error libraries

Follow the import that is already there.

- No library: a discriminated union.
- `neverthrow`: keep it. Issue 670 is open. On 2026-01-29 the maintainer said the library is feature-complete for the API he wanted, that time is limited, and that forks are welcome. Commenters named other libraries. That is not a request to migrate this project.
- `effect`: keep it. The comparison page is an API map (`ok`/`Either.right`, `err`/`Either.left`, `map`/`Either.map`, `mapErr`/`Either.mapLeft`), not a migration order. Current path: `https://effect.website/docs/v3/additional-resources/effect-vs-neverthrow`.

## fast-check

Property tests are for the pure core. The documented shape is `await fc.assert(fc.property(fc.string(), (value) => ...))`. Add one only when `fast-check` is already a devDependency.

## Sources

- https://www.typescriptlang.org/docs/handbook/2/narrowing.html
- https://www.typescriptlang.org/docs/handbook/release-notes/typescript-4-9.html
- https://www.totaltypescript.com/tsconfig-cheat-sheet
- https://typescript-eslint.io/rules/strict-boolean-expressions/
- https://biomejs.dev/linter/rules/no-excessive-cognitive-complexity/javascript/
- https://github.com/supermacro/neverthrow/issues/670
- https://effect.website/docs/v3/additional-resources/effect-vs-neverthrow
- https://fast-check.dev/docs/introduction/getting-started/
- https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/
- https://fsharpforfunandprofit.com/posts/against-railway-oriented-programming/
- https://blog.janestreet.com/effective-ml-revisited/
