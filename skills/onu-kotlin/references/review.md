# Review rubric

onu-review loads this file for a `.kt` or `.kts` diff. It adds failure patterns. It does not replace the base rubric, and it is not a list of style comments.

File a finding only when you can name the input and the wrong result.

## Look for these failures

- A `data class` or a pair of booleans that allows a combination the domain rejects. `Order(paid = true, refunded = true)` is a real value if those are independent `Boolean` fields. Name what the caller does with that value. The fix is a sealed type, not a comment.
- A boundary that does not parse. A value class or a function that accepts `""` and returns it as an id. `require` in `init` is the standard-library check. A `typealias` does not create a new type, so it does not do this job.
- `runCatching`, or `catch (e: Exception)` / `catch (e: Throwable)`, inside a coroutine, when the handler returns a fallback and never calls `currentCoroutineContext().ensureActive()`. Issue 1814 is still open: `runCatching` catches `CancellationException`, and the cancelled coroutine continues (the issue's example writes after cancel). The maintainer's later note on that issue: do not treat every `CancellationException` as this coroutine's cancellation, because `Deferred.await` can rethrow one from somewhere else (issue 3658). The pattern when a broad catch is unavoidable is `if (e is CancellationException) currentCoroutineContext().ensureActive()` before handling. `Flow.emit` is the case where the same exception must be rethrown even if this coroutine is still active. Do not file this for `runCatching` that is not in a coroutine.
- A nested `with` or `run` where an omitted `this` calls the wrong receiver. The scope-function page says overuse and nesting confuse `this` and `it`. File it when you can name the wrong call, not because a scope function exists.
- A core function that takes `MutableList` or returns its internal `mutableListOf` as a `MutableList`, so the caller appends and changes the core. Read-only `List` from `listOf` is the coding-convention fix.
- An Arrow `either` block used for a panic or a dropped connection. If the project does not import Arrow, do not ask for it. `ensure` and `ensureNotNull` are for domain checks. `mapOrAccumulate` is for collecting many failures. One expected error does not need it.

## Do not file

- `var`, `with`, or a `data class` with no overlapping states.
- A missing detekt, ktlint, Konsist, or Kotest setup. The verify script runs `ktlintCheck`, then `detekt`, then `test`, and only when the Gradle files declare them and `gradlew` is present. Konsist tests ride along with `test` when the build declares Konsist.
- Style, naming, or a scope function that is merely unfamiliar.
