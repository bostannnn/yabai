package com.example.unifiedreader.feature.journal

import androidx.compose.ui.geometry.Offset
import org.junit.Assert.assertEquals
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
    fun `soft lights beam and active bars use nested periods`() {
        assertEquals(120L, JournalLightTickMillis)
        assertEquals(60L, JournalBeamTickMillis)
        assertEquals(40L, JournalBarTickMillis)
        for (tick in 120L..1_200L step 120L) {
            assertEquals(1L, journalFrameDelay(tick - 1, JournalBeamTickMillis))
            assertEquals(1L, journalFrameDelay(tick - 1, JournalBarTickMillis))
        }
    }

    @Test
    fun `motion runs only while enabled and exposed`() {
        assertEquals(JournalStill, journalMotionEntry(125L, enabled = true, covered = true))
        assertEquals(JournalStill, journalMotionEntry(125L, enabled = false, covered = false))
        assertEquals(JournalStill, journalMotionEntry(JournalStill, enabled = true, covered = false))
        assertEquals(125L, journalMotionEntry(125L, enabled = true, covered = false))
    }

    @Test
    fun `clocks entering at different times share ticks and skip missed frames`() {
        for (period in listOf(JournalLightTickMillis, JournalBeamTickMillis, JournalBarTickMillis)) {
            var early = 121L
            var late = 158L
            repeat(10) {
                early += journalFrameDelay(early, period)
                late += journalFrameDelay(late, period)
                assertEquals(early, late)
                assertEquals(0L, early % period)
                assertEquals(period, journalFrameDelay(early, period))
            }
        }
        assertEquals(70L, journalFrameDelay(1_010L, JournalLightTickMillis))
    }

    private fun assertPoint(x: Float, y: Float, actual: Offset) {
        assertEquals(x, actual.x, Tolerance)
        assertEquals(y, actual.y, Tolerance)
    }

    private companion object {
        const val Tolerance = 0.00001f
    }
}
