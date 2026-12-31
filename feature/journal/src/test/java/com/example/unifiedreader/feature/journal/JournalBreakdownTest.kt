package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalBreakdownTest {
    @Test
    fun hourlyScaleUsesOneUnitAcrossThePlot() {
        assertEquals(emptyList<String>(), journalHourScale(999L).ticks)
        assertEquals(listOf("1m", "30s", "0"), journalHourScale(37_000L).ticks)
        assertEquals(listOf("10m", "5m", "0"), journalHourScale(540_000L).ticks)
        assertEquals(listOf("4h", "2h", "0"), journalHourScale(13_263_000L).ticks)
        assertEquals(listOf("4h", "2h", "0"), journalHourScale(14_400_000L).ticks)
        assertEquals(listOf("200h", "100h", "0"), journalHourScale(150 * 3_600_000L).ticks)
    }

    @Test
    fun theScaleHoldsEveryPeakAndNeverMoreThanHalfOfItIsEmpty() {
        for (minutes in 1L..12_000L) {
            val peak = minutes * 60_000L
            val top = journalHourScale(peak).top
            assertTrue("$minutes min of $top", top >= peak && top <= peak * 3)
        }
    }

    @Test
    fun aFingerPicksTheHourUnderIt() {
        assertEquals(0, journalHourIndex(-20f, width = 240, count = 24))
        assertEquals(0, journalHourIndex(9f, width = 240, count = 24))
        assertEquals(12, journalHourIndex(125f, width = 240, count = 24))
        assertEquals(23, journalHourIndex(900f, width = 240, count = 24))
        assertNull(journalHourIndex(10f, width = 0, count = 24))
    }

    @Test
    fun positiveTotalsBelowAMinuteKeepTheirReadingTimeWithoutRoundingUp() {
        for (millis in listOf(1L, 9_000L, 59_999L)) {
            val data = JournalBreakdown(listOf(JournalValue("Morning", millis)))
            assertEquals("<1 min", data.total)
            assertEquals("<1 min", data.format(millis))
            assertEquals("less than a minute", data.total.spokenJournalTime())
        }
        assertEquals("1 min", journalTotalDuration(119_999L))
        assertEquals("2 min", journalTotalDuration(120_000L))
    }

    @Test
    fun durationsUseSecondsOnlyForShortSessions() {
        assertEquals("0 sec", journalOverviewDuration(0L))
        assertEquals("<1 sec", journalOverviewDuration(999L))
        assertEquals("37 sec", journalOverviewDuration(37_000L))
        assertEquals("1 min", journalOverviewDuration(60_000L))
        assertEquals("2 h", journalOverviewDuration(7_200_000L))
        assertEquals("3 h 41 min", journalOverviewDuration(13_263_000L))
    }

    @Test
    fun durationAndRelativeBarsKeepTheOriginalYearAndMonth() {
        var opened = -1
        val data = timeBreakdown(
            listOf(
                JournalTimeBucket(7, "Aug", 0L, 0L),
                JournalTimeBucket(8, "Sep", 1_800_000L, 0L),
                JournalTimeBucket(9, "Oct", 3_600_000L, 0L),
            ),
            year = "2026",
        ) { opened = it }
        assertEquals("1 h 30 min", data.total)
        assertEquals("2026", data.period)
        assertEquals("0 sec", data.format(0))
        assertEquals(0.5f, data.fraction(data.rows[1]))
        assertEquals(listOf("September", "October"), data.listed.map { it.label })
        assertNull(data.rows[0].open)
        data.rows[2].open?.invoke()
        assertEquals(9, opened)
    }

    @Test
    fun zeroAndLargePageCountsKeepTheirUnitsAndPrecision() {
        val empty = JournalValue("Monday", 0)
        val data = JournalBreakdown(listOf(empty), pages = true)
        assertEquals(0f, data.fraction(empty))
        assertEquals("1 page", data.format(1))
        assertEquals("12,345 pages", data.format(12345))
    }
}
