package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalBreakdownTest {
    @Test
    fun hourlyScaleUsesOneUnitAcrossThePlot() {
        assertEquals(emptyList<String>(), journalHourTicks(999L))
        assertEquals(listOf("37s", "18.5s", "0"), journalHourTicks(37_000L))
        assertEquals(listOf("9m", "4.5m", "0"), journalHourTicks(540_000L))
        assertEquals(listOf("4h", "2h", "0"), journalHourTicks(14_400_000L))
    }

    @Test
    fun overviewUsesSecondsForShortSessionsAndKeepsDetailPrecision() {
        assertEquals("0 sec", journalOverviewDuration(0L))
        assertEquals("<1 sec", journalOverviewDuration(999L))
        assertEquals("37 sec", journalOverviewDuration(37_000L))
        assertEquals("1 min", journalOverviewDuration(60_000L))
        assertEquals("2 h", journalOverviewDuration(7_200_000L))
        assertEquals("3 h 41 min", journalOverviewDuration(13_263_000L))
        assertEquals("3:41:03", exactJournalTime(13_263_000L))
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
        assertEquals("12345 pages", data.format(12345))
    }
}
