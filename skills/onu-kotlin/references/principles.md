# Principles

Four rules. Each one is here because the loose version has a known failure.

## Illegal states

Minsky's "Make illegal states unrepresentable" example is a record that held every field of every connection state at once. The same bug in Kotlin is a `data class` whose booleans can all be true: `paid` and `refunded` together. A `data class` is the right tool for one variant's payload (equals, copy, destructuring). It is the wrong tool for a lifecycle.

Use a `sealed interface` or `sealed class`. A `when` on that type is exhaustive without `else`, so a new variant fails to compile. Direct subclasses must live in the same package.

## Parse, don't validate

Alexis King's distinction: a check that returns nothing throws away what it learned. A parse returns a narrower type. Do that at the boundary, before the program acts on the input.

For a single value, the Kotlin docs use an inline value class, which is a real type, unlike a `typealias`. On the JVM it needs `@JvmInline`. Put `require` in `init`. The documented shape rejects an empty name:

```kotlin
@JvmInline
value class Person(private val fullName: String) {
    init {
        require(fullName.isNotEmpty()) { "Full name shouldn't be empty" }
    }
}
```

A public constructor that accepts every string is not a parse.

## Core and shell

Wlaschin's note in "Against Railway-Oriented Programming": separate I/O from pure business logic, and do not model every I/O failure as a `Result`. Domain decisions are pure functions of already-parsed values. The core takes `List` and `Set` from `listOf` and `setOf`, not `MutableList` or `arrayListOf`, so the shell cannot change the core's collection through an alias. Prefer `val` in the core.

## Domain errors, not a Result chain

Use a returned error for an expected domain outcome. Do not use it for panics or for every infrastructure failure. Wlaschin's limits that matter here:

- A `Result` is for expected control flow. It is a poor stack trace.
- If the caller does not care which error it was, do not invent a large error union.
- Private control flow can throw.
- Do not force callers outside this codebase to learn a Result library.

If the project already imports `arrow.core.raise`, use that. Otherwise a sealed error type. Do not add Arrow.

`runCatching` and `kotlin.Result` are a separate trap in coroutines. See the review rubric. They are not the default domain-error type.
