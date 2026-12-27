package com.example.unifiedreader.feature.library

import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryStripColumnTest {
    @Test
    fun `the front book comes first and every book once`() {
        assertEquals(listOf(2, 0, 1, 3), stripOrder(front = 2, count = 4))
        assertEquals(listOf(0, 1), stripOrder(front = 0, count = 2))
        assertEquals(listOf(0, 1), stripOrder(front = 7, count = 2))
        assertEquals(emptyList<Int>(), stripOrder(front = 0, count = 0))
    }

    @Test
    fun `the pile gives its front cover to the column when it is there`() {
        assertEquals(1f, pileAsColumn(0.99f, scrolled = false), 0f)
        assertEquals(0f, pileAsColumn(1f, scrolled = false), 0f)
        // In a scrolled column the front book lies somewhere else.
        assertEquals(1f, pileAsColumn(0.5f, scrolled = true), 0f)
        assertEquals(0f, pileAsColumn(0.99f, scrolled = true), 0.01f)
    }
}
