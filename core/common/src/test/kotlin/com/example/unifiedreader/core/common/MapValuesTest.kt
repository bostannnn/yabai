package com.example.unifiedreader.core.common

import org.junit.Assert.assertEquals
import org.junit.Test

class MapValuesTest {
    @Test
    fun `null results are dropped and surviving keys keep their iteration order`() {
        val pages = linkedMapOf("z" to "1", "b" to "", "a" to "2")

        val result = pages.mapNotNullValues { key, page ->
            page.takeIf { it.isNotEmpty() }?.let { "$key-$it" }
        }

        assertEquals(listOf("z" to "z-1", "a" to "a-2"), result.toList())
    }
}
