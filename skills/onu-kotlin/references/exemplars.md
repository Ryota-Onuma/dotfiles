# Exemplars

## State

Bad. `paid` and `refunded` can both be true. `receipt` then returns `"both"` for a state the domain does not have.

```kotlin
data class Order(val paid: Boolean, val refunded: Boolean, val amount: Int)

fun receipt(order: Order): String {
    if (order.paid && order.refunded) return "both"
    if (order.paid) return "paid"
    return "open"
}
```

Good. Each variant exists on its own. `when` has no `else`.

```kotlin
sealed interface Order {
    data class Open(val amount: Int) : Order
    data class Paid(val amount: Int) : Order
}

fun receipt(order: Order): String = when (order) {
    is Order.Open -> "open"
    is Order.Paid -> "paid"
}
```

## Boundary

Bad. Every string is a name, including `""`.

```kotlin
@JvmInline
value class Name(val value: String)
```

Good. `init` plus `require` is the inline-class example from the Kotlin docs.

```kotlin
@JvmInline
value class Name(val value: String) {
    init {
        require(value.isNotEmpty()) { "empty name" }
    }
}
```

## Cancellation

Bad. `delay` throws `CancellationException`, `runCatching` stores it, and `getOrElse` returns a fallback. The coroutine continues after cancel.

```kotlin
suspend fun load(): User = runCatching { fetch() }.getOrElse { fallback() }
```

Good enough when a broad catch is required. In a `suspend` function, `currentCoroutineContext().ensureActive()` rethrows only if this coroutine is cancelled.

```kotlin
suspend fun load(): User {
    try {
        return fetch()
    } catch (e: Throwable) {
        if (e is CancellationException) currentCoroutineContext().ensureActive()
        return fallback()
    }
}
```

Prefer not catching `Throwable`. A sealed return is the domain-error path. This block is only the cancellation escape hatch.
