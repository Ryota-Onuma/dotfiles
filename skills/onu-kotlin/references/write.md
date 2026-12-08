# Write

Do these steps in order.

1. Model each lifecycle as a `sealed interface`. `when` has one branch per variant and no `else`. Use a `data class` for a variant's fields, not for the lifecycle itself.
2. At the I/O boundary, parse. A single wrapped value is an `@JvmInline value class` with `require` in `init`. Do not leave a public constructor that accepts the illegal value.
3. Expected domain errors:
   - The project already imports `arrow.core.raise`: use `either`, `bind`, `ensure`, and `ensureNotNull`. Use `mapOrAccumulate` only when the caller needs every failure, not the first one. `raise` is for a domain error, not for a dropped database.
   - No Arrow import: return a sealed type. Do not add Arrow.
4. In a `suspend` function, do not call `runCatching` and turn the failure into a fallback. `runCatching` catches `CancellationException`, so a cancelled coroutine keeps running. If you must catch `Throwable`, call `currentCoroutineContext().ensureActive()` when the exception is a `CancellationException`, before you handle it. A bare `throw e` is not always right: the exception can come from another coroutine. You usually should not catch `Throwable` at all.
5. In the core, use `val`, `listOf`, and `setOf`. Do not nest `with` or `run`. Omitting `this` hides which receiver a call uses.
6. Run `bash scripts/verify-kotlin.sh --repo <project>`. Fix every `fail`. Leave every `skip` as a skip and say which tool was missing. Do not add ktlint, detekt, Konsist, or Kotest.
7. If `kotest-property` is already a test dependency, add a property for the pure function. Do not add the dependency. The verify script's test task runs it. Konsist architecture tests run only when the project already has them.
