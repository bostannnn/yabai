package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Test

class JournalStreakTest {
    @Test
    fun `today counts when read and otherwise yesterday can end the run`() {
        val today = journalDate("2026-12-29", 18)
        val snapshot = reads("2026-12-26", "2026-12-27", "2026-12-28", "2026-12-29")
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, today)
        val daysRead = snapshot.readingEpochDays()
        assertEquals("In a row now", month.summary(today, daysRead).streak.label)
        assertEquals("4 days · best 4", month.summary(today, daysRead).streak.value)
        assertEquals("4 days · best 4", month.summary(journalDate("2026-12-30"), daysRead).streak.value)
        assertEquals("0 days · best 4", month.summary(journalDate("2026-12-31"), daysRead).streak.value)
    }

    @Test
    fun `a finish without reading breaks both runs and progress without minutes counts`() {
        val today = journalDate("2026-12-29", 18)
        val snapshot = JournalSnapshot(
            events = listOf(
                figureEvent(journalDate("2026-12-28", 12), JournalReadingEventType.FINISHED),
                figureEvent(today, JournalReadingEventType.CONTINUED),
            ),
            sessions = listOf(figureSession(journalDate("2026-12-26", 23, 55), 10)),
        )
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, today)
        val daysRead = snapshot.readingEpochDays()
        assertEquals(month.activityDays.filter { it.heatValue > 0 }.map { it.epochDay }.toSet(), daysRead)
        assertEquals("1 day · best 2", month.summary(today, daysRead).streak.value)
        val past = month.summary(journalDate("2027-01-01"), daysRead)
        assertEquals("Longest run", past.streak.label)
        assertEquals("2 days", past.streak.value)
        assertEquals("Of 31", past.daysLine(JournalPeriod.MONTH))
    }

    @Test
    fun `now reaches into December but best starts in January in both layouts`() {
        val today = journalDate("2027-01-02", 18)
        val snapshot = reads("2026-12-29", "2026-12-31", "2027-01-01", "2027-01-02")
        val daysRead = snapshot.readingEpochDays()
        for (period in JournalPeriod.entries) {
            val overview = computePeriodOverview(snapshot, period, today)
            assertEquals("3 days · best 2", overview.summary(today, daysRead).streak.value)
        }
    }

    @Test
    fun `yesterday can be in the previous year even when today has no time`() {
        val today = journalDate("2027-01-01")
        val snapshot = reads("2026-12-30", "2026-12-31")
        val year = computePeriodOverview(snapshot, JournalPeriod.YEAR, today)
        assertEquals("2 days · best 0", year.summary(today, snapshot.readingEpochDays()).streak.value)
    }

    private fun reads(vararg dates: String) = JournalSnapshot(
        sessions = dates.map { figureSession(journalDate(it, 12), 10) },
    )
}
