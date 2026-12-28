package com.example.unifiedreader.feature.journal

import androidx.compose.ui.geometry.Offset
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalMotionTest {
    @Test
    fun `a bar starts at four percent and eases out over half a second`() {
        assertEquals(0.04f, journalBarRise(0L, 0), Tolerance)
        assertEquals(0.69625f, journalBarRise(125L, 0), Tolerance)
        assertEquals(0.94f, journalBarRise(250L, 0), Tolerance)
        assertEquals(1f, journalBarRise(500L, 0), Tolerance)
        assertEquals(1f, journalBarRise(8_000L, 0), Tolerance)
    }

    @Test
    fun `positive bars grow from the baseline without disappearing below the minimum`() {
        assertEquals(4f, journalBarHeight(100f, 3f, 0L, 0), Tolerance)
        assertEquals(3f, journalBarHeight(40f, 3f, 0L, 0), Tolerance)
        assertEquals(37.6f, journalBarHeight(40f, 3f, 268L, 1), Tolerance)
        assertEquals(3f, journalBarHeight(1f, 3f, 500L, 0), Tolerance)
    }

    @Test
    fun `each hour delays the same rise by eighteen milliseconds`() {
        for (index in 0..23) {
            val start = index * 18L
            assertEquals(0.04f, journalBarRise(0L, index), Tolerance)
            assertEquals(0.04f, journalBarRise(start, index), Tolerance)
            assertEquals(0.94f, journalBarRise(start + 250L, index), Tolerance)
            assertEquals(1f, journalBarRise(start + 500L, index), Tolerance)
        }
    }

    @Test
    fun `the shimmer peaks travel ninety five milliseconds apart every eight seconds`() {
        assertEquals(0f, journalBarShimmer(0L, 23), Tolerance)
        assertEquals(0.30f, journalBarShimmer(140L, 0), Tolerance)
        assertEquals(0.30f, journalBarShimmer(235L, 1), Tolerance)
        assertEquals(0.15f, journalBarShimmer(460L, 0), Tolerance)
        assertEquals(0f, journalBarShimmer(780L, 0), Tolerance)
        assertEquals(0f, journalBarShimmer(7_500L, 0), Tolerance)
        assertEquals(0.30f, journalBarShimmer(8_235L, 1), Tolerance)
    }

    @Test
    fun `still bars are full height without a shimmer`() {
        assertEquals(1f, journalBarRise(JournalStill, 23), Tolerance)
        assertEquals(0f, journalBarShimmer(JournalStill, 0), Tolerance)
    }

    @Test
    fun `the two ordinary pools glide and drift on different periods`() {
        assertPoint(0.87f, 0.14f, journalGlowCenter(false, 0, 0L))
        assertPoint(0.95f, 0.14f, journalGlowCenter(false, 0, 4_000L))
        assertPoint(0.79f, 0.14f, journalGlowCenter(false, 0, 12_000L))
        assertPoint(0.05f, 1.04f, journalGlowCenter(false, 1, 0L))
        assertPoint(0.17f, 0.98f, journalGlowCenter(false, 1, 5_000L))
        assertPoint(-0.07f, 1.10f, journalGlowCenter(false, 1, 15_000L))
    }

    @Test
    fun `the aurora has three independent pools and a bending beam`() {
        assertPoint(0.52f, 0.40f, journalGlowCenter(true, 0, 5_000L))
        assertPoint(0.94f, 0.06f, journalGlowCenter(true, 1, 3_000L))
        assertPoint(0.54f, 1.02f, journalGlowCenter(true, 2, 4_000L))
        assertPoint(0f, 0f, journalBeamShift(1, 0L))
        assertPoint(0f, 0.08f, journalBeamShift(0, 4_000L))
        assertPoint(0.08660254f, 0.13f, journalBeamShift(1, 4_000L))
        assertPoint(0.10f, -0.12124356f, journalBeamShift(2, 4_000L))
        assertPoint(0f, -0.09f, journalBeamShift(3, 4_000L))
    }

    @Test
    fun `one reading hour stops requesting frames after its staggered rise`() {
        val hours = List(24) { if (it == 23) 1L else 0L }
        val onlyHour = journalOnlyReadingHour(hours)
        assertEquals(23, onlyHour)
        assertTrue(journalNeedsFrame(500L, onlyHour))
        assertFalse(journalNeedsFrame(914L, onlyHour))
        assertFalse(journalNeedsFrame(8_000L, onlyHour))
    }

    @Test
    fun `other filled hours can shimmer and panel lights keep moving only while exposed`() {
        assertEquals(JournalStill, journalMotionEntry(125L, enabled = true, covered = true))
        assertEquals(JournalStill, journalMotionEntry(125L, enabled = false, covered = false))
        assertEquals(JournalStill, journalMotionEntry(JournalStill, enabled = true, covered = false))
        assertEquals(125L, journalMotionEntry(125L, enabled = true, covered = false))
        assertTrue(journalNeedsFrame(8_000L, journalOnlyReadingHour(listOf(1L, 0L, 1L))))
        assertTrue(journalNeedsFrame(8_000L, journalOnlyReadingHour(null)))
    }

    @Test
    fun `the clock schedules twenty four ticks per second without catching up missed frames`() {
        var elapsed = 0L
        repeat(24) { elapsed += journalFrameDelay(elapsed) }
        assertEquals(1_000L, elapsed)
        assertEquals(32L, journalFrameDelay(1_010L))
        assertEquals(1L, journalFrameDelay(1_249L))
    }

    private fun assertPoint(x: Float, y: Float, actual: Offset) {
        assertEquals(x, actual.x, Tolerance)
        assertEquals(y, actual.y, Tolerance)
    }

    private companion object {
        const val Tolerance = 0.00001f
    }
}
