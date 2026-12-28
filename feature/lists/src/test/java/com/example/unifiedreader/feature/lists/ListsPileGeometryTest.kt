package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ListsPileGeometryTest {
    private val metrics = AppFolderDrawerMetrics(pitch = 132f, edge = 8f)

    @Test
    fun `a blank and its neighbours give the same distance after headings and earlier bands`() {
        val band = ListsBand(first = 17, columns = 3, rows = 300)
        val line = band.first + 200 * band.columns
        repeat(band.columns) { across ->
            assertEquals(26430f, band.scrolled(line + across, -30, metrics.pitch), 0f)
        }
        assertFalse(16 in band.items)
        assertFalse(917 in band.items)
    }

    @Test
    fun `only the front and four edges need a home beyond the lazy window`() {
        val band = ListsBand(3, 2, 300)
        val short = List(120) { ListsPileSlot(band, 0, it, 120) }
        val long = List(300) { ListsPileSlot(band, 1, it, 300) }
        assertEquals((115..119).toList(), short.filter { it.retained }.map { it.row })
        assertTrue(long.none { it.retained })
        val end = metrics.scrolledTo(299)
        for (scroll in listOf(metrics.scrolledTo(119), metrics.scrolledTo(200), end)) {
            assertEquals(listOf(0f, 8f, 16f, 24f, 32f), short.takeLast(5).map { it.pose(scroll, metrics).shift })
            assertTrue(short[114].pose(scroll, metrics).depth > AppFolderDrawerMetrics.Hidden)
            assertEquals(0f, short.last().pose(scroll, metrics).depth, 0f)
        }
        assertEquals(12f, short.last().pose(end + 20f, metrics).shift, 0f)
        assertEquals(12f, top(long.last(), end + 20f), 0f)
    }

    @Test
    fun `one folder waits at the top even when the next place has hundreds`() {
        val only = ListsPileSlot(ListsBand(4, 3, 400), column = 2, row = 0, count = 1)
        assertEquals(24f, top(only, -24f), 0f)
        assertEquals(0f, top(only, metrics.scrolledTo(398)), 0f)
        assertEquals(-10f, top(only, metrics.scrolledTo(399) + 10f), 0f)
    }

    @Test
    fun `a partly filled row slides over its own column and the other column waits`() {
        val band = ListsBand(4, 2, 3)
        val left = ListsPileSlot(band, 0, 1, 3)
        val right = ListsPileSlot(band, 1, 1, 2)
        val half = (metrics.scrolledTo(1) + metrics.scrolledTo(2)) / 2
        assertFalse(right.retained)
        assertEquals(8f, top(right, half), 0f)
        assertEquals(8f, top(right, metrics.scrolledTo(2)), 0f)
        assertEquals(0f, right.pose(half, metrics).depth, 0f)
        assertEquals(0.5f, left.pose(half, metrics).depth, 0f)
        assertEquals(16f, top(ListsPileSlot(band, 0, 2, 3), metrics.scrolledTo(2)), 0f)
    }

    @Test
    fun `letter jumps put the whole row in front and stop adding edges after four rows`() {
        val band = ListsBand(9, 3, 20)
        for (index in 0 until 60) {
            val offset = band.offsetFor(index, metrics)
            assertEquals(-8 * minOf(index / 3, 4), offset)
            assertEquals(9 + index / 3 * 3, band.rowStart(index))
            val distance = band.scrolled(band.rowStart(index), -offset, metrics.pitch)
            assertEquals(index / 3 * 3, band.front(distance, metrics))
        }
    }

    @Test
    fun `a letter tapped in the second column stays highlighted in its row`() {
        val band = ListsBand(6, 3, 10)
        val starts = listOf('A' to 0, 'B' to 4, 'C' to 5, 'D' to 9)
        assertEquals('A', band.letterAt(3, starts, null))
        assertEquals('B', band.letterAt(3, starts, 'B' to 4))
        assertEquals('C', band.letterAt(6, starts, 'B' to 4))
    }

    @Test
    fun `a single column still follows the phone drawer past the last stop`() {
        val phone = AppFolderDrawerMetrics(112f, 8f)
        val band = ListsBand(2, 1, 12)
        repeat(band.rows) { row ->
            val slot = ListsPileSlot(band, 0, row, band.rows)
            for (scroll in -10..1500 step 5) {
                val at = scroll.toFloat()
                val pose = slot.pose(at, phone)
                assertEquals(phone.top(row, at, band.rows), row * phone.pitch - at + pose.shift, 0.001f)
                assertEquals(phone.depth(row, at, band.rows), pose.depth, 0f)
            }
        }
    }

    private fun top(slot: ListsPileSlot, scroll: Float): Float {
        val origin = if (slot.retained) 0f else slot.row * metrics.pitch - scroll
        return origin + slot.pose(scroll, metrics).shift
    }
}
