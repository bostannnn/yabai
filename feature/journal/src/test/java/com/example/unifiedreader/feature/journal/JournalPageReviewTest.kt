package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalPageReviewTest {
    private val start = journalDate("2026-01-01", 10)
    private val comic = figureSession(start, 20).copy(
        itemKind = ReadableItemKind.COMIC, mediaType = JournalMediaType.COMIC, format = FormatType.CBZ,
        fromPercent = 0.1, toPercent = 0.2,
    )

    @Test
    fun unresolvedFileBorrowsCataloguePagesAndPace() {
        val session = comic.copy(
            sourceType = SourceType.BOOKORBIT, remoteSessionId = "5",
            endedAtEpochMillis = start + FullHour, durationMillis = FullHour, toPercent = 0.4,
        )
        val catalog = session.toItemRef().toReadableItem().copy(pageCount = 500)
        fun checkReading(count: Int?, expected: Int, line: String, pace: String) {
            val snapshot = JournalStateComputer { start }.snapshot(
                emptyList(), listOf(session.copy(pageCount = count)), emptyList(), mapOf(catalog.id to catalog),
            )
            val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, start)
            assertEquals(expected, month.stats.pagesRead)
            assertEquals(expected, month.whatYouRead().read.single().pages)
            assertEquals(expected, month.dayEntries(month.activityDays.single()).single().pages)
            val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), start + FullHour))
            for (rows in listOf(journalDays(month, snapshot, start), log.rows)) {
                assertEquals(line, rows.filterIsInstance<JournalDaysRow.Sitting>().single().line)
            }
            assertEquals(pace, log.facts.single { it.name == "pace" }.value)
        }
        checkReading(null, 0, "10% to 40%", "30% an hour")
        checkReading(100, 30, "Pages 10 to 40", "30 p/h")
    }

    @Test
    fun statusOnlyFinishExtendsRecordedSittingToLastPage() {
        val session = comic.copy(fromPercent = 0.8, toPercent = 0.9, pageCount = 100)
        val finish = figureEvent(session.endedAtEpochMillis, JournalReadingEventType.FINISHED).copy(
            format = session.format, itemKind = session.itemKind, fromPage = null, toPage = 100, pageCount = 100, toPercent = 1.0,
        )
        val unchanged = finish.copy(fromPage = 100, fromPercent = 1.0)
        assertEquals(10, computeStats(listOf(unchanged), listOf(session)).pagesRead)
        val snapshot = JournalStateComputer { start }.snapshot(listOf(finish), listOf(session), emptyList())
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, start)
        assertEquals(1, month.activityDays.single().finishedCount)
        assertEquals(10, month.stats.pagesRead)
        val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), start))
        for (rows in listOf(journalDays(month, snapshot, start), log.rows)) {
            assertEquals("Pages 80 to 90", rows.filterIsInstance<JournalDaysRow.Sitting>().single().line)
        }
    }

    @Test
    fun additivePages() {
        val feb = journalDate("2026-02-02")
        val trace = figureEvent(feb, JournalReadingEventType.CONTINUED).copy(
            format = comic.format, itemKind = comic.itemKind, fromPercent = 0.2, toPercent = 0.4, fromPage = null, toPage = null,
        )
        val catalog = comic.toItemRef().toReadableItem().copy(pageCount = 100)
        val snapshot = JournalStateComputer { feb }.snapshot(listOf(trace), listOf(comic), emptyList(), mapOf(catalog.id to catalog))
        val year = computePeriodOverview(snapshot, JournalPeriod.YEAR, start)
        val months = listOf(start, feb).map { computePeriodOverview(snapshot, JournalPeriod.MONTH, it).stats.pagesRead }
        assertEquals(listOf(10, 20), months)
        assertEquals(months.sum(), snapshot.yearStats.comicPagesRead)
        assertEquals(months.sum(), year.stats.pagesRead)
        assertEquals(months.sum(), year.pagesBars().sumOf { it.pages })
        assertEquals(months.sum(), year.whatYouRead().read.single().pages)
        assertEquals(months, year.activityDays.map { year.dayEntries(it).single().pages })
    }

    @Test
    fun overnightFinish() {
        for (date in listOf("2026-12-01", "2027-01-01")) {
            val midnight = journalDate(date)
            val visit = figureSession(midnight - 10 * TestMinute, 30).copy(fromPercent = 0.9, toPercent = 1.0, pageCount = 100)
            val finish = figureEvent(visit.endedAtEpochMillis, JournalReadingEventType.FINISHED)
                .copy(fromPage = null, toPage = null, fromPercent = 0.9, toPercent = 1.0, pageCount = 100)
            val snapshot = JournalStateComputer { midnight }.snapshot(listOf(finish), listOf(visit), emptyList())
            val before = computePeriodOverview(snapshot, JournalPeriod.MONTH, visit.startedAtEpochMillis)
            val after = computePeriodOverview(snapshot, JournalPeriod.MONTH, midnight)
            assertEquals(10, before.stats.pagesRead)
            assertEquals(0, after.stats.pagesRead)
            assertEquals(1, after.activityDays.single().finishedCount)
            assertEquals(0, after.dayEntries(after.activityDays.single()).single().pages)
            assertEquals(0, after.whatYouRead().read.single().pages)
            val year = computePeriodOverview(snapshot, JournalPeriod.YEAR, visit.startedAtEpochMillis)
            assertEquals(10, year.stats.pagesRead)
            assertEquals(10, year.pagesBars().sumOf { it.pages })
            val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), midnight))
            for (rows in listOf(journalDays(before, snapshot, midnight), log.rows)) {
                assertEquals("90% to 100%", rows.filterIsInstance<JournalDaysRow.Sitting>().single().line)
            }
            assertEquals(10, computeStats(listOf(finish)).pagesRead)
            val partial = visit.copy(toPercent = 0.95)
            val recovered = JournalStateComputer { midnight }.snapshot(listOf(finish), listOf(partial), emptyList())
            val period = computePeriodOverview(recovered, JournalPeriod.MONTH, visit.startedAtEpochMillis)
            assertEquals(10, period.stats.pagesRead)
            assertEquals("90% to 100%", journalDays(period, recovered, midnight).filterIsInstance<JournalDaysRow.Sitting>().single().line)
        }
    }

    @Test
    fun finishExtendsLastSession() {
        val midnight = journalDate("2026-12-01")
        val visit = figureSession(midnight - 10 * TestMinute, 30).copy(fromPercent = 0.9, toPercent = 0.95, pageCount = 100)
        val finish = figureEvent(visit.endedAtEpochMillis, JournalReadingEventType.FINISHED)
            .copy(fromPage = null, toPage = null, fromPercent = 0.95, toPercent = 1.0)
        val snapshot = JournalStateComputer { midnight }.snapshot(listOf(finish), listOf(visit), emptyList())
        val year = computePeriodOverview(snapshot, JournalPeriod.YEAR, midnight)
        assertEquals(10, year.stats.pagesRead)
        assertEquals(listOf(10, 0), year.activityDays.map { it.pagesRead })
        assertEquals(10, year.whatYouRead().read.single().pages)
    }

    @Test
    fun comicEventThreshold() {
        val event = figureEvent(start, JournalReadingEventType.CONTINUED).copy(
            format = comic.format, itemKind = comic.itemKind, pageCount = 100,
            fromPage = null, toPage = null, fromPercent = 0.242, toPercent = 0.25,
        )
        assertEquals(0, computeStats(listOf(event)).pagesRead)
        assertEquals(1, computeStats(listOf(event.copy(fromPage = 24, toPage = 25))).pagesRead)
        assertEquals(0, computeStats(listOf(event.copy(pageCount = null, toPercent = 0.75))).pagesRead)
    }

    @Test
    fun overlapHours() {
        val full = figureSession(start, 60)
        val partial = figureSession(start + 59 * TestMinute, 31).copy(durationMillis = TestMinute)
        val sessions = listOf(full, partial)
        val month = computePeriodOverview(JournalSnapshot(sessions = sessions), JournalPeriod.MONTH, start)
        val hours = month.hourlyReading(sessions)
        val grid = rhythmGrid(sessions, start, start + 2 * FullHour)[localDate(start).dayOfWeek.ordinal]
        assertEquals(61 * TestMinute, month.stats.readingTimeMillis)
        for (values in listOf(hours.map { it.totalMillis }, grid)) {
            assertEquals(FullHour, values[10])
            assertEquals(TestMinute, values[11])
            assertEquals(month.stats.readingTimeMillis, values.sum())
        }
    }

    @Test
    fun overlapStaysLocal() {
        val full = figureSession(start, 60)
        val partial = figureSession(start + 59 * TestMinute, 31).copy(durationMillis = TestMinute)
        val duplicate = full.copy(id = "copy")
        val sessions = listOf(duplicate, full, partial)
        val month = computePeriodOverview(JournalSnapshot(sessions = sessions), JournalPeriod.MONTH, start)
        val hours = month.hourlyReading(sessions)
        assertEquals(FullHour, hours[10].totalMillis)
        assertEquals(TestMinute, hours[11].totalMillis)
        assertEquals(61 * TestMinute, month.stats.readingTimeMillis)
    }

    @Test
    fun duplicateRanges() {
        val a = comic.copy(fromPage = 1, toPage = 21)
        val b = a.copy(id = "b", durationMillis = 15 * TestMinute)
        val other = a.copy(id = "c", itemId = "other")
        val stats = computeStats(emptyList(), listOf(a, b, other))
        assertEquals(40 * TestMinute, stats.readingTimeMillis)
        assertEquals(40, stats.pagesRead)
        assertEquals(20, computeStats(emptyList(), listOf(a, a.copy(id = "d"))).pagesRead)
        assertEquals(40, computeStats(emptyList(), listOf(a, b.copy(fromPage = 21, toPage = 41))).pagesRead)
    }

    @Test
    fun comicThreshold() {
        val brief = comic.copy(durationMillis = TestMinute, pageCount = 100, fromPercent = 0.2451, toPercent = 0.2449)
        fun checkLine(session: JournalReadingSession, expected: String?, pages: Int) {
            val snapshot = JournalStateComputer { start }.snapshot(emptyList(), listOf(session), emptyList())
            val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, start)
            assertEquals(expected, journalDays(month, snapshot, start).filterIsInstance<JournalDaysRow.Sitting>().single().line)
            assertEquals(pages, month.stats.pagesRead)
        }
        checkLine(brief, "Opened briefly", 0)
        checkLine(brief.copy(fromPercent = 0.2449, toPercent = 0.2451), "Opened briefly", 0)
        checkLine(brief.copy(fromPercent = 0.242, toPercent = 0.25), "Opened briefly", 0)
        checkLine(brief.copy(fromPercent = 0.24, toPercent = 0.25), "Pages 24 to 25", 1)
        checkLine(brief.copy(pageCount = null, toPercent = 0.1), "Opened briefly", 0)
        checkLine(brief.copy(fromPage = 25, toPage = 24, toPercent = 0.5), "Went back", 0)
        checkLine(brief.copy(fromPage = 25, toPage = 26), "Pages 25 to 26", 1)
        assertNull(brief.toPercent.pageAt(null))
    }
}
