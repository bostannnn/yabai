package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Test

class JournalChartFrameTest {
    private val values = listOf(1L, 0L, 2L)
    private val peak = listOf(false, false, true)

    @Test
    fun `one reading hour stops after its staggered rise even when an empty slot is selected`() {
        val hours = List(24) { if (it == 23) 1L else 0L }
        val selected = List(24) { it == 0 }
        assertEquals(440L, journalChartFrameDelay(0L, 0L, hours, selected))
        assertEquals(20L, journalChartFrameDelay(500L, 500L, hours, selected))
        assertEquals(7L, journalChartFrameDelay(913L, 913L, hours, selected))
        assertEquals(JournalStill, journalChartFrameDelay(914L, 914L, hours, selected))
        assertEquals(JournalStill, journalChartFrameDelay(8_000L, 8_000L, hours, selected))
    }

    @Test
    fun `without shimmer the last filled bar ends the clock`() {
        val solid = listOf(true, false, true)
        assertEquals(40L, journalChartFrameDelay(0L, 0L, values, solid))
        assertEquals(20L, journalChartFrameDelay(500L, 500L, values, solid))
        assertEquals(JournalStill, journalChartFrameDelay(536L, 536L, values, solid))
        assertEquals(JournalStill, journalChartFrameDelay(100L, JournalStill, values, peak))
        assertEquals(JournalStill, journalChartFrameDelay(100L, 0L, listOf(0L), listOf(false)))
    }

    @Test
    fun `the first sweep overlaps the rise then sleeps until hour zero shimmers again`() {
        assertEquals(40L, journalChartFrameDelay(560L, 560L, values, peak))
        assertEquals(21L, journalChartFrameDelay(779L, 779L, values, peak))
        assertEquals(6_740L, journalChartFrameDelay(780L, 780L, values, peak))
        assertEquals(20L, journalChartFrameDelay(7_500L, 7_500L, values, peak))
        assertEquals(40L, journalChartFrameDelay(7_520L, 7_520L, values, peak))
        assertEquals(6_740L, journalChartFrameDelay(8_780L, 8_780L, values, peak))
    }

    @Test
    fun `selection changes the next wave and the wake stays on the uptime grid`() {
        assertEquals(6_503L, journalChartFrameDelay(1_017L, 1_000L, values, peak))
        val first = listOf(true, false, false)
        assertEquals(6_703L, journalChartFrameDelay(1_017L, 1_000L, values, first))
    }

    @Test
    fun `widely separated hours sleep even within a sweep`() {
        val hours = List(24) { if (it == 0 || it == 1 || it == 23) 1L else 0L }
        val selected = List(24) { it == 1 }
        assertEquals(720L, journalChartFrameDelay(1_000L, 1_000L, hours, selected))
        assertEquals(40L, journalChartFrameDelay(1_720L, 1_720L, hours, selected))
        assertEquals(4_555L, journalChartFrameDelay(2_965L, 2_965L, hours, selected))
    }

    @Test
    fun `even a full day skips over half the ticks in each eight second cycle`() {
        val hours = List(24) { 1L }
        val selected = List(24) { it == 12 }
        var elapsed = 0L
        repeat(2) { cycle ->
            // 75 ticks through the last bar clearing at 3000 ms, then 13 from 7520 through 8000 ms.
            repeat(88) {
                elapsed += journalChartFrameDelay(elapsed, elapsed, hours, selected)
            }
            assertEquals((cycle + 1) * 8_000L, elapsed)
        }
    }
}
