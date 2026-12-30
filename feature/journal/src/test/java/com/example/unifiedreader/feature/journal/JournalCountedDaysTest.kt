package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalCountedDaysTest {
    private val midnight = journalDate("2027-01-01")
    private val start = midnight - 10 * TestMinute
    private val visit = figureSession(start, 30)
    private val trace = figureEvent(journalDate("2026-12-04"), JournalReadingEventType.CONTINUED)
        .copy(fromPage = null, toPage = null, toPercent = 0.34)

    @Test
    fun finding18WholeSittingAtNewYear() {
        val split = listOf(figureSession(start, 10), figureSession(midnight + TestMinute, 20))
        for (sessions in listOf(listOf(visit), split)) {
            val progress = trace.copy(occurredAtEpochMillis = sessions.last().endedAtEpochMillis)
            val snapshot = JournalStateComputer { midnight }.snapshot(listOf(progress), sessions, emptyList())
            assertEquals(setOf(localDate(start).toEpochDay()), snapshot.readingEpochDays())
            for (period in JournalPeriod.entries) {
                val before = computePeriodOverview(snapshot, period, start)
                val after = computePeriodOverview(snapshot, period, midnight)
                assertBefore(before, snapshot)
                assertTrue(after.isEmpty)
                assertTrue(after.activityDays.isEmpty())
                assertEquals(0L, after.stats.readingTimeMillis)
                assertEquals(0L, after.hourlyReading(sessions).sumOf { it.totalMillis })
                assertTrue(after.whatYouRead().read.isEmpty())
                assertTrue(journalDays(after, snapshot, midnight).isEmpty())
                assertTrue(journalSittings(sessions).startingIn(after).isEmpty())
                assertEquals(0L, rhythmGrid(sessions, midnight, after.periodEndEpochMillis).sumOf { it.sum() })
            }
            val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), midnight))
            assertEquals("30 min", log.facts.first().value)
            assertEquals(31, log.rows.filterIsInstance<JournalDaysRow.Day>().single().day.dayOfMonth)
        }
    }

    private fun assertBefore(before: JournalPeriodOverview, snapshot: JournalSnapshot) {
        val total = 30 * TestMinute
        val day = before.activityDays.single()
        assertEquals(31, day.dayOfMonth)
        assertEquals(total, day.readingMillis)
        assertEquals(total, before.dayEntries(day).single().readingMillis)
        assertEquals(total, before.whatYouRead().read.single().readingMillis)
        assertEquals(total, before.stats.readingTimeMillis)
        assertEquals(total, before.summary(start).millisPerReadingDay)
        assertEquals(1, before.summary(start).readingDays)
        assertEquals(total, journalSittings(snapshot.sessions).startingIn(before).single().readingMillis)
        assertEquals("30 min", journalDays(before, snapshot, start).filterIsInstance<JournalDaysRow.Day>().single().duration)
        val hours = before.hourlyReading(snapshot.sessions)
        assertEquals(total, hours.sumOf { it.totalMillis })
        assertEquals(20 * TestMinute, hours[0].totalMillis)
        assertEquals(10 * TestMinute, hours[23].totalMillis)
        if (before.period == JournalPeriod.YEAR) assertEquals(total, before.averageReadingTimeBuckets.last().totalMillis)
        val grid = rhythmGrid(snapshot.sessions, before.periodStartEpochMillis, before.periodEndEpochMillis)
        assertEquals(20 * TestMinute, grid[localDate(midnight).dayOfWeek.ordinal][0])
        assertEquals(total, grid.sumOf { it.sum() })
    }

    @Test
    fun finding18ListsFinishedDuringSitting() {
        val snapshot = JournalSnapshot(sessions = listOf(visit))
        val list = JournalFinishedList("list", "Only", start, midnight + TestMinute, 1, 0, 0L, emptyList(), listOf(visit.itemId))
        for (choice in listOf(JournalSourceChoice.All, JournalSourceChoice(SourceType.LOCAL))) {
            val shown = listOf(list).forJournalSource(choice, snapshot).single()
            assertEquals(30 * TestMinute, shown.readMillis)
            assertEquals(localDate(start), localDate(shown.finishedAtEpochMillis))
        }
    }

    @Test
    fun finding19TraceRowsAndLog() {
        val comic = trace.copy(id = "c", itemId = "comic", itemKind = ReadableItemKind.COMIC, toPage = 24)
        val unknown = trace.copy(id = "u", itemId = "unknown", toPercent = null)
        val later = trace.copy(id = "p", occurredAtEpochMillis = trace.occurredAtEpochMillis + FullHour, toPercent = 0.45)
        val rows = timeline(listOf(later, trace, comic, unknown))
        val traces = rows.filterIsInstance<JournalDaysRow.Trace>()
        assertEquals(3, traces.size)
        assertEquals(setOf("Reached 45%", "Reached page 24", "Read, no time recorded"), traces.map { it.line }.toSet())
        for (row in traces) {
            val log = checkNotNull(journalReadingLog(row.summary, start))
            assertTrue(log.rows.any { it is JournalDaysRow.Trace })
        }
        assertNull(rows.filterIsInstance<JournalDaysRow.Day>().single { it.day.dayOfMonth == 4 }.duration)
        assertEquals("Reached 34%", timeline(listOf(trace)).filterIsInstance<JournalDaysRow.Trace>().single().line)
    }

    @Test
    fun finding19GapSkipsTraceDays() {
        val rows = timeline(listOf(trace))
        assertTrue(rows.none { it is JournalDaysRow.Gap })
        assertEquals(listOf(7, 4, 1), rows.filterIsInstance<JournalDaysRow.Day>().map { it.day.dayOfMonth })
        val withTime = trace.copy(occurredAtEpochMillis = journalDate("2026-12-01"))
        assertTrue(timeline(listOf(withTime)).none { it is JournalDaysRow.Trace })
    }

    @Test
    fun finding19TabletHasScrollTarget() {
        val rows = timeline(listOf(trace))
        val index = rows.dayIndices().getValue(trace.localDayKey())
        assertEquals(4, (rows[index] as JournalDaysRow.Day).day.dayOfMonth)
    }

    @Test
    fun finding18HoursKeepEveryMillisecondAfterOverlap() {
        val overlapping = listOf(visit, figureSession(midnight, 25))
        val partial = listOf(visit.copy(durationMillis = 100_001L))
        for (sessions in listOf(overlapping, partial)) {
            val month = computePeriodOverview(JournalSnapshot(sessions = sessions), JournalPeriod.MONTH, start)
            val hours = month.hourlyReading(sessions)
            assertEquals(month.stats.readingTimeMillis, hours.sumOf { it.totalMillis })
            assertEquals(month.stats.readingTimeMillis, rhythmGrid(sessions, start, midnight).sumOf { it.sum() })
        }
        val hours = computePeriodOverview(JournalSnapshot(sessions = overlapping), JournalPeriod.MONTH, start).hourlyReading(overlapping)
        assertEquals(25 * TestMinute, hours[0].totalMillis)
        assertEquals(10 * TestMinute, hours[23].totalMillis)
    }

    @Test
    fun finding19TraceAndBestStayOnChosenServer() {
        val other = trace.copy(id = "other", itemId = "other", sourceType = SourceType.KAVITA)
        val local = trace.copy(occurredAtEpochMillis = journalDate("2026-12-03"))
        val raw = JournalSnapshot(events = listOf(local, other))
        val snapshot = raw.forJournalSource(JournalSourceChoice(SourceType.LOCAL), JournalStateComputer { start })
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, start)
        val rows = journalDays(month, snapshot, start)
        assertEquals("book", rows.filterIsInstance<JournalDaysRow.Trace>().single().summary.item.itemId)
        assertEquals("0 days · best 1", month.summary(start, snapshot.readingEpochDays()).streak.value)
        assertEquals(setOf(local.localDayKey()), rows.dayIndices().keys)
    }

    private fun timeline(events: List<JournalReadingEvent>): List<JournalDaysRow> {
        val sessions = listOf("2026-12-01", "2026-12-07").map { figureSession(journalDate(it), 15) }
        val snapshot = JournalStateComputer { start }.snapshot(events, sessions, emptyList())
        return journalDays(computePeriodOverview(snapshot, JournalPeriod.MONTH, start), snapshot, start)
    }
}
