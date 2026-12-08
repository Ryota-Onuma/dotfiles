---
name: onu-kotlin
description: "Implements, designs, and reviews Kotlin and Kotlin script. Use when writing or changing .kt or .kts, when designing Kotlin types or error handling, and when reviewing a Kotlin diff."
compatibility: "Bash and Python 3. Runs scripts/verify-kotlin.sh. Uses Gradle ktlint, detekt, and the test task only when the project already declares them and has a wrapper."
metadata:
  author: personal
  version: "1.0"
---

# Kotlin

Two modes. Do not mix their freedom.

## Write

Low freedom. Follow [references/write.md](references/write.md) in order. Before you finish, run exactly:

```bash
bash scripts/verify-kotlin.sh --repo <project>
```

Do not add flags. Do not add Gradle plugins or dependencies. A step result of `skip` means the tool is absent. A `fail` means change the code.

## Review

Higher freedom. Read [references/review.md](references/review.md) and use it as a rubric, not a quota. Report a miss only when you can name an input and a wrong result. onu-review loads that file for `.kt` and `.kts` diffs. Do not paste it into onu-review.

## Principles

Read [references/principles.md](references/principles.md) when you design types or errors.

1. Make illegal states unrepresentable.
2. Parse at the boundary into a type that keeps what you learned.
3. Keep domain decisions pure. Do I/O in the shell.
4. Return a value for an expected domain error. Do not wrap every call in a Result.

## On demand

- [references/exemplars.md](references/exemplars.md) — good and bad snippets
- [references/tools.md](references/tools.md) — lint, Arrow, coroutines, tests
