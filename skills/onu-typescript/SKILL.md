---
name: onu-typescript
description: "Implements, designs, and reviews TypeScript and TSX. Use when writing or changing .ts or .tsx, when designing TypeScript types or error handling, and when reviewing a TypeScript diff."
compatibility: "Bash and Python 3. Runs scripts/verify-ts.sh. Uses Biome, tsc, typescript-eslint, and the project test script only when they are already installed."
metadata:
  author: personal
  version: "1.0"
---

# TypeScript

Two modes. Do not mix their freedom.

## Write

Low freedom. Follow [references/write.md](references/write.md) in order. The error-library and tsconfig rules in that file are mandatory. Before you finish, run exactly:

```bash
bash scripts/verify-ts.sh --repo <project>
```

Do not add flags. Do not install tools and do not run `npx`. A step result of `skip` means the tool is absent. A `fail` means change the code. Do not silence a failure with `any`, `as`, or `!`.

## Review

Higher freedom. Read [references/review.md](references/review.md) and use it as a rubric, not a quota. Report a miss only when you can name an input and a wrong result. onu-review loads that file for `.ts` and `.tsx` diffs. Do not paste it into onu-review.

## Principles

Read [references/principles.md](references/principles.md) when you design types or errors.

1. Make illegal states unrepresentable.
2. Parse at the boundary into a type that keeps what you learned.
3. Keep domain decisions pure. Do I/O in the shell.
4. Return a value for an expected domain error. Do not wrap every call in a Result.

## On demand

- [references/exemplars.md](references/exemplars.md) — good and bad snippets
- [references/tools.md](references/tools.md) — tsconfig, lint, libraries, fast-check
