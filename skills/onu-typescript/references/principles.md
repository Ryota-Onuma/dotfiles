# Principles

Four rules. Each one is here because the loose version has a known failure.

## Illegal states

A set of booleans, plus a payload that is only sometimes present, can represent combinations the domain rejects. Minsky's "Make illegal states unrepresentable" example is the same shape: one record held every field for every connection state, including combinations that could not happen. The fix is one variant per state, and each variant carries only its own fields.

In TypeScript that is a discriminated union: a shared literal property such as `kind`. The handbook narrows on that property. Close the switch with the handbook exhaustiveness check, an assignment to `never`:

```ts
default: {
  const _exhaustiveCheck: never = view;
  return _exhaustiveCheck;
}
```

A new variant then fails to compile. The handbook does not define a function named `assertNever`. A local function that accepts `never` is the same check.

## Parse, don't validate

Alexis King's distinction: a check that returns nothing throws away what it learned. A parse returns a narrower type. Do that at the boundary, before the program acts on the input. A boolean `isValid(raw)` followed by continued use of `raw` is the failure. The next line still has the wide type.

For an identifier, the narrow type is an intersection brand (`string & { readonly UserId: unique symbol }`). That is not a TypeScript language feature named "brand". The constructor must be the parse, not `raw as UserId`.

## Core and shell

Wlaschin's note in "Against Railway-Oriented Programming": separate I/O from pure business logic, and do not model every I/O failure as a `Result`. Domain decisions are pure functions of already-parsed values. Reading, writing, and logging stay in the shell.

## Domain errors, not a Result chain

Use a returned error for an expected domain outcome (rejected order, unknown id). Do not use it for panics (programmer bugs, exhaustion) or for every infrastructure failure. Wlaschin's limits that matter here:

- A `Result` is for expected control flow. It is a poor stack trace.
- If the caller does not care which error it was, do not invent a large error union.
- Private control flow can throw. You do not need `bind` through a local loop.
- Do not force callers who are not in this codebase to learn a Result library.

If the project already imports `neverthrow` or `effect`, use that import. Otherwise a discriminated union is enough. Do not add a library.
