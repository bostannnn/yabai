package com.example.unifiedreader

import org.junit.Assert.assertEquals
import org.junit.Test

class RemoteCatalogFetchTest {
    @Test
    fun removalPolicyDoesNotChangeCatalogValueOrDefaultBehavior() {
        val original = RemoteCatalogFetch(emptyList(), listOf("entry"))
        val filtered = original.withProgressRemovals { it - "hidden" }
        val removed = setOf("hidden", "gone")
        assertEquals(original, filtered)
        assertEquals(original.hashCode(), filtered.hashCode())
        assertEquals(original.toString(), filtered.toString())
        assertEquals(setOf("gone"), filtered.progressRemovals(removed))
        assertEquals(removed, original.progressRemovals(removed))
    }
}
