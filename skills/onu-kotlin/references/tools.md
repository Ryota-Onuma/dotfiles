# Tools

Checked 2026-12-08. Do not add a plugin or a library the project does not already use.

## Checker

`scripts/verify-kotlin.sh` always reports three steps, in order: `ktlint`, `detekt`, `test`.

It runs a step only when a root Gradle file (or a version catalog under `gradle/`) mentions the tool and `gradlew` exists. The tasks are `ktlintCheck` (jlleitschuh plugin and the ktlint Gradle integration) and `detekt`. The test step is `./gradlew test`. If the build mentions Konsist, the test step says so. Konsist tests live in the test source set, so they run there. A separate `konsistCheck` task is run only when that name appears in the Gradle files.

No wrapper means `skip`. The script does not call a globally installed Gradle, because that can download a distribution. It does not support Maven goals. It never edits the build.

## Scope functions

The language page lists `let`, `run`, `with`, `apply`, and `also`. It says to avoid overusing them, to avoid nesting, and to be careful chaining, because `this` and `it` get confused. `with` and `run` expose the receiver as `this`, which you can omit.

## Arrow

Use it only when the project already imports it. The Raise page maps `flatMap` to `either { bind() }`, and names `ensure`, `raise`, and `mapOrAccumulate` on `Raise`. `ensureNotNull` is the null check that raises a domain error instead of throwing. Typed errors are for logical failures. A dropped connection stays an exception.

## Coroutines

`kotlinx.coroutines` issue 1814 is open. `runCatching` catches `CancellationException`. The 2024-02-14 maintainer comment says a correct broad catch calls `ensureActive()` rather than assuming every `CancellationException` belongs to this coroutine. See the review rubric.

## Tests

Kotest's property module is a separate dependency (`io.kotest:kotest-property`). It generates inputs instead of one hand-picked example. Add a property only when that dependency is already on the test classpath. This note does not name a test function, because the intro page does not show one.

Konsist is a structural test API (`Konsist.scopeFromProject()`, and `assertArchitecture` with `Layer`). Use an existing test. Do not add the dependency, and do not invent a package layout.

detekt is the static analyzer. ktlint is the formatter and linter behind `ktlintCheck`.

## Sources

- https://kotlinlang.org/docs/idioms.html
- https://kotlinlang.org/docs/coding-conventions.html
- https://kotlinlang.org/docs/inline-classes.html
- https://kotlinlang.org/docs/sealed-classes.html
- https://kotlinlang.org/docs/scope-functions.html
- https://arrow-kt.io/learn/typed-errors/from-either-to-raise/
- https://github.com/Kotlin/kotlinx.coroutines/issues/1814
- https://detekt.dev/
- https://docs.konsist.lemonappdev.com/
- https://kotest.io/docs/proptest/property-based-testing.html
- https://github.com/JLLeitschuh/ktlint-gradle
- https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/
- https://fsharpforfunandprofit.com/posts/against-railway-oriented-programming/
- https://blog.janestreet.com/effective-ml-revisited/
