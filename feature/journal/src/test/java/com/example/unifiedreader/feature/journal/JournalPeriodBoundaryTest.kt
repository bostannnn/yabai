package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test

class JournalPeriodBoundaryTest {
    @Test
    fun `a sitting crossing into February counts all pages and time in January`() {
        assertStartPeriodTotals("2026-02-01", JournalPeriod.MONTH)
    }

    @Test
    fun `a sitting crossing New Year counts all pages and time in December and the starting year`() {
        assertStartPeriodTotals("2027-01-01", JournalPeriod.YEAR)
        assertStartPeriodTotals("2027-01-01", JournalPeriod.MONTH)
    }

    @Test
    fun `a short pause over New Year keeps both sessions in the starting month and year`() {
        val midnight = journalDate("2027-01-01")
        val first = figureSession(midnight - 10 * TestMinute, 8).copy(fromPage = 10, toPage = 14)
        val second = figureSession(midnight + 2 * TestMinute, 18).copy(fromPage = 14, toPage = 25)
        val sessions = listOf(second, first)
        fun snapshot(at: Long) = JournalStateComputer { at }.snapshot(emptyList(), sessions, emptyList())
        val before = snapshot(midnight - 1)
        val after = snapshot(midnight)

        for (stats in listOf(before.monthStats, before.yearStats)) {
            assertEquals(26 * TestMinute, stats.bookReadingTimeMillis)
            assertEquals(15, stats.bookPagesRead)
        }
        for (stats in listOf(after.monthStats, after.yearStats)) {
            assertEquals(0L, stats.bookReadingTimeMillis)
            assertEquals(0, stats.bookPagesRead)
        }
    }

    private fun assertStartPeriodTotals(date: String, period: JournalPeriod) {
        val midnight = journalDate(date)
        val session = figureSession(midnight - 10 * TestMinute, 30).copy(fromPage = 10, toPage = 25)
        for (source in SourceType.entries) {
            val snapshot = JournalSnapshot(sessions = listOf(session.copy(sourceType = source)))
            val before = computePeriodOverview(snapshot, period, midnight - 1)
            val after = computePeriodOverview(snapshot, period, midnight)

            assertEquals(15, before.stats.pagesRead)
            assertEquals(0, after.stats.pagesRead)
            assertEquals(30 * TestMinute, before.stats.readingTimeMillis)
            assertEquals(0L, after.stats.readingTimeMillis)
            assertEquals(15, before.activityDays.sumOf { it.pagesRead })
            assertEquals(0, after.activityDays.sumOf { it.pagesRead })
            assertEquals(30 * TestMinute, before.activityDays.sumOf { it.readingMillis })
            assertEquals(0L, after.activityDays.sumOf { it.readingMillis })
        }
    }
}
