package com.example.unifiedreader.ui.components

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AppFolderDrawerMetricsTest {
    private val drawer = AppFolderDrawerMetrics(pitch = 112f, edge = 8f)

    @Test
    fun `at rest the folders lie 112 apart and nothing is covered`() {
        repeat(9) { index ->
            assertEquals(index * 112f, drawer.top(index, 0f, 9), 0f)
            assertEquals(0f, drawer.depth(index, 0f, 9), 0f)
        }
    }

    @Test
    fun `pulling the drawer down past its top keeps the folders together`() {
        assertEquals(30f, drawer.top(0, -30f, 9), 0f)
        assertEquals(142f, drawer.top(1, -30f, 9), 0f)
    }

    /** The numbers of the prototype's pile() with step 8 and folders 112 apart, up to the fifth folder. */
    @Test
    fun `the first folders move as in the prototype`() {
        for (scrolled in 0..416 step 13) {
            val at = (0..8).map { k -> maxOf(k * 112f - scrolled, k * 8f) }
            for (k in 0..4) assertEquals("folder $k at $scrolled", at[k], drawer.top(k, scrolled.toFloat(), 9), 0.01f)
            val covered = covers(at).sum()
            assertEquals("depth at $scrolled", covered, drawer.depth(0, scrolled.toFloat(), 9), 0.01f)
        }
    }

    private fun covers(at: List<Float>) = at.zipWithNext { here, next ->
        (1f - (next - here - 8f) / (112f - 8f)).coerceIn(0f, 1f)
    }

    @Test
    fun `however many lists there are, four edges show above the folder in front`() {
        for (index in listOf(4, 5, 40, 400)) {
            val scrolled = drawer.scrolledTo(index)
            assertEquals(index.toFloat(), drawer.reached(scrolled, 1000), 0.01f)
            assertEquals(32f, drawer.top(index, scrolled, 1000), 0.1f)
            assertEquals(0f, drawer.top(index - 4, scrolled, 1000), 0.1f)
            assertTrue(drawer.depth(index - 5, scrolled, 1000) > AppFolderDrawerMetrics.Hidden)
        }
    }

    @Test
    fun `no folder jumps, whichever way it is scrolled`() {
        val count = 12
        for (index in 0 until count) {
            var before = drawer.top(index, 0f, count)
            for (scrolled in 1..1600) {
                val now = drawer.top(index, scrolled.toFloat(), count)
                assertTrue("folder $index at $scrolled moved ${before - now}", before - now in -0.01f..1.01f)
                before = now
            }
        }
    }

    @Test
    fun `the pile leaves with its last folder`() {
        val end = drawer.scrolledTo(2)
        assertEquals(16f, drawer.top(2, end, 3), 0.01f)
        assertEquals(-84f, drawer.top(2, end + 100f, 3), 0.01f)
        assertEquals(-92f, drawer.top(1, end + 100f, 3), 0.01f)
        assertEquals(0f, drawer.depth(2, end + 100f, 3), 0f)
    }

    @Test
    fun `a covered folder is smaller and darker, up to a limit`() {
        assertEquals(1f, AppFolderDrawerMetrics.scale(0f), 0f)
        assertEquals(0.966f, AppFolderDrawerMetrics.scale(1f), 0.0001f)
        assertEquals(0.83f, AppFolderDrawerMetrics.scale(9f), 0.0001f)
        assertEquals(0.2f, AppFolderDrawerMetrics.dim(1f), 0.0001f)
        assertEquals(0.62f, AppFolderDrawerMetrics.dim(4f), 0f)
    }
}
