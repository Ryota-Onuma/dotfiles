# Review rubric

onu-review loads this file for a `.ts` or `.tsx` diff. It adds failure patterns. It does not replace the base rubric, and it is not a list of style comments.

File a finding only when you can name the input and the wrong result. Use `file`, `line`, `scenario`, and `evidence`.

## Look for these failures

- Overlapping flags. `{ loading: boolean; error: boolean; user: User | null }` allows `loading` and `error` together, and allows `user` to be null when both flags are false. A non-null assertion on `user` then throws, or the first flag wins and hides the error.
- A lie at the boundary. `return raw as UserId` or `JSON.parse(text) as Payment` accepts a value that was never parsed. Empty input, a missing field, or an unexpected discriminant goes through. `as const` and `satisfies` are not this pattern.
- A switch on a discriminant with no `never` default. Adding a variant compiles and falls through. The handbook check is `const _exhaustiveCheck: never = value`.
- An index used as if it were defined. With `noUncheckedIndexedAccess`, `arr[i]` is `T | undefined`. Without that flag, an out-of-range index is still typed as `T` and throws at runtime. Name the index.
- `any` flowing into a typed call. `recommended-type-checked` includes `no-unsafe-argument`, `no-unsafe-assignment`, `no-unsafe-call`, `no-unsafe-member-access`, `no-unsafe-return`, `no-unsafe-enum-comparison`, `no-unsafe-unary-minus`, `no-unsafe-declaration-merging`, and `no-unsafe-function-type`. The finding is the unchecked value, not the absence of the lint config.
- A boolean condition that collapses two outcomes. `strict-boolean-expressions` is in neither `recommended` nor `strict-type-checked`. Do not ask to enable it. If the project already enables it, or if the condition is wrong without it: `if (flag)` when `flag` is `boolean | null` treats null and false the same way (`allowNullableBoolean` defaults to false). `if (count)` is a finding only when `0` is a valid count that takes the wrong branch.

## Do not file

- Cognitive complexity, naming, or formatting. Biome's `noExcessiveCognitiveComplexity` is off unless the project enables it. The verify script runs `biome check` as configured.
- A missing library, a missing `strict` flag, or a missing fast-check test, unless that absence is the bug you can already show with an input.
- `Result` used for one expected domain error. The failure is wrapping panics and I/O, or a chain whose caller never reads the error.
