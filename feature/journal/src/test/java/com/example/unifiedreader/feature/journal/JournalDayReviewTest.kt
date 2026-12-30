package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalDayReviewTest {
    private val start = journalDate("2026-12-01", 9)
    private val a = figureSession(start, 20)
    private val b = figureSession(start, 10, "other")
    private val computer = JournalStateComputer { start }

    @Test
    fun refreshDay() {
        val old = overview(computer.snapshot(emptyList(), listOf(a), emptyList()))
        val page = JournalSheetPage.Day(old.activityDays.single().localDayKey)
        val current = overview(computer.snapshot(emptyList(), listOf(a, b), emptyList()))
        val resolved = checkNotNull(page.resolve(current))
        assertEquals("30 min", journalDaySummary(resolved.day))
        assertEquals(resolved.day.readingMillis, resolved.entries.sumOf { it.readingMillis })
        assertNull(page.resolve(overview(JournalSnapshot())))
    }

    @Test
    fun tabletTrace() {
        val trace = figureEvent(start, JournalReadingEventType.CONTINUED).copy(toPercent = 0.34)
        val snapshot = computer.snapshot(listOf(trace), listOf(b), emptyList())
        val month = overview(snapshot)
        val rows = journalDays(month, snapshot, start)
        val selected = checkNotNull(month.activityDays.single().calendarActivity())
        var target = -1
        rows.dayIndices().selectDay(selected) { target = it }
        assertEquals(selected, (rows[target] as JournalDaysRow.Day).day)
        assertEquals("other", rows.filterIsInstance<JournalDaysRow.Sitting>().single().summary.item.itemId)
        val row = rows.filterIsInstance<JournalDaysRow.Trace>().single()
        var opened: JournalSheetPage? = null
        row.openLog { opened = it }
        assertEquals(JournalSheetPage.ReadingLog(trace.itemId), opened)
        assertEquals("Reached 34%", journalReadingLog(row.summary, start)!!.rows.filterIsInstance<JournalDaysRow.Trace>().single().line)
    }

    @Test
    fun finishOnlyDateStaysVisibleInBothCalendarsWithoutCountingAsReading() {
        val finish = figureEvent(start, JournalReadingEventType.FINISHED)
        val snapshot = computer.snapshot(listOf(finish), emptyList(), emptyList())
        for (period in JournalPeriod.entries) {
            val overview = computePeriodOverview(snapshot, period, start)
            val day = checkNotNull(overview.activityDays.single().calendarActivity())
            assertEquals(1, day.finishedCount)
            assertEquals(0, day.heatValue)
            assertEquals(0, overview.summary(start).readingDays)
        }
    }

    @Test
    fun finishOnlyGap() {
        val finish = figureEvent(journalDate("2026-12-05"), JournalReadingEventType.FINISHED).copy(itemId = "other")
        val snapshot = computer.snapshot(listOf(finish), listOf(a, figureSession(journalDate("2026-12-09"), 10)), emptyList())
        val rows = journalDays(overview(snapshot), snapshot, start)
        assertEquals(listOf(9, 5, 1), rows.filterIsInstance<JournalDaysRow.Day>().map { it.day.dayOfMonth })
        assertEquals("7 days without reading", rows.filterIsInstance<JournalDaysRow.Gap>().single().label)
    }

    private fun overview(snapshot: JournalSnapshot) = computePeriodOverview(snapshot, JournalPeriod.MONTH, start)
}
