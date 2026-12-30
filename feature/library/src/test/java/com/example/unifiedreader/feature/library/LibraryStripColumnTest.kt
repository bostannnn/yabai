package com.example.unifiedreader.feature.library

import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryStripColumnTest {
    @Test
    fun aDistantStripRowIsIndexedWithoutSortingThePile() {
        assertEquals(99_998, stripIndex(0, front = 99_998, count = 100_000))
        assertEquals(99_997, stripIndex(99_998, front = 99_998, count = 100_000))
        assertEquals(99_999, stripIndex(99_999, front = 99_998, count = 100_000))
    }

    @Test
    fun `the front book comes first and every book once`() {
        fun stripOrder(front: Int, count: Int) = List(count) { stripIndex(it, front, count) }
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
