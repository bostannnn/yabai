package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalFigureCorrectionsTest {
    private val now = journalDate("2026-12-03", 18)
    private val book = figureSession(now, 20)
    private val comic = book.copy(
        itemKind = ReadableItemKind.COMIC, mediaType = JournalMediaType.COMIC, format = FormatType.CBZ,
        fromPercent = 0.01, toPercent = 0.24, sourceType = SourceType.BOOKORBIT,
    )

    @Test
    fun finding22TypicalSitting() {
        assertEquals(5 * TestMinute, sittingFigures(figureSittings(5, 5, 5, 5, 5, 5, 5, 5, 5, 120))!!.typicalMillis)
        assertEquals(8 * TestMinute, sittingFigures(figureSittings(35, 14, 11, 10, 8, 7, 6, 2))!!.typicalMillis)
        assertTrue(sittingFigures(figureSittings(5, 5, 6, 11))!!.conclusion!!.contains("longest was 11 min"))
    }

    @Test
    fun finding20BestThroughToday() {
        fun run(date: String, length: Int) = List(length) { figureSession(journalDate(date) + it * 24 * FullHour, 10) }
        val recent = run("2026-11-24", 10)
        val earlier = run("2026-09-10", 12)
        val future = run("2026-12-04", 15)
        fun streak(sessions: List<JournalReadingSession>, at: Long = now): String {
            val snapshot = JournalSnapshot(sessions = sessions)
            val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, at)
            return month.summary(now, snapshot.readingEpochDays()).streak.value
        }
        assertEquals("10 days · best 10", streak(recent))
        assertEquals("10 days · best 12", streak(recent + earlier + future))
        assertEquals("7 days", streak(recent + earlier, journalDate("2026-11-30")))
    }

    @Test
    fun finding21OverlappingDevices() {
        val sessions = listOf(book, book.copy(id = "another"))
        val snapshot = JournalStateComputer { now }.snapshot(emptyList(), sessions, emptyList())
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
        assertEquals(20 * TestMinute, journalSittings(sessions).single().readingMillis)
        assertEquals(20 * TestMinute, month.stats.readingTimeMillis)
        assertEquals(20 * TestMinute, month.hourlyReading(sessions).sumOf { it.totalMillis })
        assertEquals("20 min", journalDays(month, snapshot, now).filterIsInstance<JournalDaysRow.Sitting>().single().duration)
        assertEquals("20 min", journalReadingLog(snapshot.itemSummaries.single(), now)!!.facts.first().value)
        val partial = listOf(book, figureSession(now + 10 * TestMinute, 20), figureSession(now + 35 * TestMinute, 5))
        assertEquals(35 * TestMinute, journalSittings(partial).single().readingMillis)
    }

    @Test
    fun finding21LatestReadOnly() {
        val january = figureSession(journalDate("2026-01-06"), 400).copy(fromPercent = 0.0, toPercent = 1.0)
        val december = figureSession(journalDate("2026-12-01"), 30).copy(fromPercent = 0.0, toPercent = 0.1)
        val first = figureEvent(journalDate("2026-01-14"), JournalReadingEventType.FINISHED)
        val last = figureEvent(now, JournalReadingEventType.FINISHED).copy(fromPercent = 0.0)
        val entry = first.toItemRef().toJournalEntry(8, "", now, now)
        val snapshot = JournalStateComputer { now }.snapshot(listOf(last, first), listOf(january, december), listOf(entry))
        val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), now))
        assertEquals(listOf("30 min", "1", "20% an hour", "3 days"), log.facts.map { it.value })
        assertEquals("1", log.count)
        assertEquals("2", log.listCount)
        assertEquals(december.startedAtEpochMillis, log.chart?.start)
        val heading = log.rows.filterIsInstance<JournalDaysRow.EarlierRead>().single()
        assertEquals("Earlier read · finished 14 January 2026 · 9 days · 6 h 40 min", heading.label)
        assertEquals("6 h 40 min", (log.rows[log.rows.indexOf(heading) + 2] as JournalDaysRow.Sitting).duration)
        val year = computePeriodOverview(snapshot, JournalPeriod.YEAR, now)
        val marks = journalDays(year, snapshot, now).filterIsInstance<JournalDaysRow.Mark>().filter { it.finished }
        assertEquals(listOf(8, null), marks.map { it.rating })
        assertEquals(listOf(8, null), log.rows.filterIsInstance<JournalDaysRow.Mark>().map { it.rating })
    }

    @Test
    fun finding17ComicPagesAfterPull() {
        val catalog = comic.toItemRef().toReadableItem().copy(pageCount = 100)
        for (session in listOf(comic, comic.copy(pageCount = 100))) {
            val items = if (session.pageCount == null) mapOf(catalog.id to catalog) else emptyMap()
            val snapshot = JournalStateComputer { now }.snapshot(emptyList(), listOf(session), emptyList(), items)
            val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
            assertEquals(23, snapshot.monthStats.comicPagesRead)
            assertEquals(23, month.activityDays.single().pagesRead)
            assertEquals(23, month.whatYouRead().read.single().pages)
            assertEquals("Pages 1 to 24", journalDays(month, snapshot, now).filterIsInstance<JournalDaysRow.Sitting>().single().line)
        }
        val event = figureEvent(now, JournalReadingEventType.CONTINUED).copy(
            itemKind = comic.itemKind, format = comic.format, sourceType = comic.sourceType,
            fromPage = null, toPage = null, fromPercent = 0.01, toPercent = 0.24,
        )
        val items = mapOf(catalog.id to catalog)
        assertEquals(23, computeStats(listOf(event), catalogItemsById = items).comicPagesRead)
        assertEquals(23, computeActivityDays(listOf(event), catalogItemsById = items).single().pagesRead)
        assertEquals("Reached page 24", event.traceLine(catalog.pageCount))
        assertEquals(23, event.copy(pageCount = 100).positivePageDelta())
    }

    @Test
    fun calendarAndDayHeaderUseOneSum() {
        val sessions = listOf(now, now + FullHour).map { figureSession(it, 21).copy(durationMillis = 20 * TestMinute + 40_000L) }
        val snapshot = JournalStateComputer { now }.snapshot(emptyList(), sessions, emptyList())
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
        val day = month.activityDays.single()
        assertEquals("41m", formatJournalCellMinutes(day.readingMillis))
        assertEquals("41 min", journalDaySummary(day))
        assertEquals("41 min", journalDays(month, snapshot, now).filterIsInstance<JournalDaysRow.Day>().single().duration)
    }

    @Test
    fun wentBackNeedsAWholeStep() {
        fun line(session: JournalReadingSession): String? {
            val snapshot = JournalStateComputer { now }.snapshot(emptyList(), listOf(session), emptyList())
            val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
            return journalDays(month, snapshot, now).filterIsInstance<JournalDaysRow.Sitting>().single().line
        }
        val quick = book.copy(durationMillis = TestMinute, fromPercent = 0.35, toPercent = 0.349)
        assertEquals("Opened briefly", line(quick))
        assertEquals("Opened briefly", line(quick.copy(toPercent = 0.356)))
        assertEquals("Went back", line(quick.copy(toPercent = 0.34)))
        assertNull(line(quick.copy(durationMillis = 2 * TestMinute)))
        assertEquals("Went back", line(comic.copy(fromPage = 25, toPage = 24)))
        assertEquals("Opened briefly", line(comic.copy(fromPage = 24, toPage = 24, durationMillis = TestMinute)))
    }
}
