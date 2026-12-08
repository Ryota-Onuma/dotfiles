# Write

Do these steps in order. Do not skip one because a later tool might catch it.

1. Model each state as a discriminated union. On every switch over that union, add the `never` assignment from the handbook. Do not use a boolean pair (`loading` and `error`) for one lifecycle.
2. At the I/O boundary, parse into that union or into a branded id. The parse function is the only place that sees the raw input. Do not use `as` to silence a checker error, and do not use `!`. The one allowed `as` is the brand cast after the check, inside that parse function. TypeScript has no brand keyword, so the intersection needs this cast. `satisfies` checks a value without widening it. `as const` is not a domain parse.
3. Expected domain errors use whatever the project already imports.
   - `neverthrow` or `effect` already in the imports: keep using it. Do not replace it.
   - Neither import: return a discriminated union. Do not add a dependency.
   - Do not put panics or ordinary I/O failure into that union.
4. Put the decision in a pure function. The shell does the read and the write.
5. Run `bash scripts/verify-ts.sh --repo <project>`. Fix every `fail`. Leave every `skip` as a skip and say which tool was missing. Do not install, and do not run `npx`.
6. If `fast-check` is already a devDependency, add one `fc.assert(fc.property(...))` for the pure function. Do not add the dependency. Do not property-test the shell.
7. Do not edit `tsconfig` or enable a lint rule the project does not already use. If you are creating the first `tsconfig.json` because the task asked for one, set `strict`, `noUncheckedIndexedAccess`, and `noImplicitOverride`. Do not add `noImplicitReturns`, `noUnusedLocals`, `noUnusedParameters`, or `noFallthroughCasesInSwitch`. Those are the flags the Total TypeScript cheat sheet calls noisy.
