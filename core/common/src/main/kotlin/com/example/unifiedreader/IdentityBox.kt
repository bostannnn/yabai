package com.example.unifiedreader

/** A cache key that compares and hashes the wrapped reference without traversing its contents. */
class IdentityBox<T>(
    private val value: T,
) {
    override fun equals(other: Any?): Boolean = other is IdentityBox<*> && value === other.value

    override fun hashCode(): Int = System.identityHashCode(value)
}
