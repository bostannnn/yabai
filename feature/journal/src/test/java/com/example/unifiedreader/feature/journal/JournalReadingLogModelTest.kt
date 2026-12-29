package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalReadingLogModelTest {
    private val now = journalDate("2026-12-29", 23, 59)
    private val start = journalDate("2026-12-10", 9)
    private val visit = figureSession(start, 30).copy(fromPercent = 0.1, toPercent = 0.2)
    private val finish = figureEvent(journalDate("2026-12-28", 18), JournalReadingEventType.FINISHED)

    @Test
    fun `reading uses the catalog for author and EPUB pages even with position numbers`() {
        val catalog = visit.toItemRef().toReadableItem().copy(pageCount = 190, bookMetadata = BookMetadata(author = "Oona Fitch"))
        val book = book(visit.copy(fromPage = 1, toPage = 90)).copy(catalogItem = catalog)
        val log = model(book)
        assertEquals("Reading", log.state)
        assertEquals("Oona Fitch", log.author)
        assertEquals(listOf("so far", "sitting", "pace", "left"), log.facts.map { it.name })
        assertEquals(listOf("30 min", "1", "38 p/h", "4 h"), log.facts.map { it.value })
        assertNull(log.chart)
    }

    @Test
    fun `latest finish replaces time left with inclusive days and stops the chart`() {
        val early = finish.copy(occurredAtEpochMillis = start)
        val later = figureSession(journalDate("2026-12-12"), 15).copy(toPercent = 1.0)
        val log = model(book(later, visit).copy(events = listOf(finish, early)))
        assertEquals("Finished 28 Dec", log.state)
        assertEquals("19 days", log.fact("to finish"))
        assertEquals("45 min", log.fact("total"))
        assertNull(log.fact("left"))
        assertEquals(finish.occurredAtEpochMillis, log.chart?.end)
        assertEquals("28 Dec", log.chart?.endLabel)
        val sameDay = finish.copy(occurredAtEpochMillis = visit.endedAtEpochMillis)
        val short = model(book(figureSession(start, 10)).copy(events = listOf(sameDay)))
        assertNull(short.fact("pace"))
        assertEquals("1 day", short.fact("to finish"))
        assertEquals("Finished 10 Dec", model(book(visit).copy(events = listOf(sameDay))).state)
    }

    @Test
    fun `a finish before closing the reader counts until another sitting starts even at zero`() {
        val last = figureSession(start + FullHour, 30).copy(toPercent = 0.996)
        val at = last.endedAtEpochMillis - 2 * TestMinute
        val done = book(visit, last).copy(events = listOf(finish.copy(occurredAtEpochMillis = at)))
        val log = model(done)
        assertEquals("Finished 10 Dec", log.state)
        assertEquals("1 day", log.fact("to finish"))
        assertNull(log.fact("left"))
        val chart = checkNotNull(log.chart)
        assertEquals(JournalLogPoint(at, 1.0), chart.points.last())
        assertEquals(at, chart.end)
        assertTrue(chart.description.contains("100% at the finish on 10 Dec"))
        val restart = figureSession(start + 2 * FullHour, 10).copy(toPercent = 0.0)
        val again = model(done.copy(sessions = done.sessions + restart))
        assertEquals("Reading", again.state)
        assertEquals("today · 0%", again.chart?.endLabel)
        assertEquals("5 h", again.fact("left"))
    }

    @Test
    fun `reading again keeps the earlier sitting in the count time pace and chart`() {
        val again = figureSession(journalDate("2026-12-29", 8), 30).copy(fromPercent = 0.0, toPercent = 0.05)
        val log = model(book(again, visit).copy(events = listOf(finish)))
        assertEquals("Reading", log.state)
        assertEquals("1 h", log.fact("so far"))
        assertEquals("2", log.fact("sittings"))
        assertEquals("15% an hour", log.fact("pace"))
        assertEquals("6 h 20 min", log.fact("left"))
        assertEquals(now, log.chart?.end)
        assertEquals(listOf(0.2, 0.05), log.chart?.points?.map { it.share })
    }

    @Test
    fun `pace needs thirty active forward minutes and estimates from the latest place`() {
        val back = figureSession(start + FullHour, 40).copy(fromPercent = 0.3, toPercent = 0.1)
        val still = figureSession(start + 2 * FullHour, 30).copy(fromPercent = 0.1, toPercent = 0.1)
        val short = model(book(visit.copy(durationMillis = 29 * TestMinute), back, still))
        assertEquals(listOf("so far", "sittings"), short.facts.map { it.name })
        val log = model(book(visit.copy(fromPercent = 0.17), back, still))
        assertEquals("6% an hour", log.fact("pace"))
        assertEquals("15 h", log.fact("left"))
        assertEquals("1 h 40 min", log.fact("so far"))
        assertNull(model(book(visit, figureSession(start + FullHour, 10))).fact("left"))
        assertNull(model(book(visit.copy(toPercent = 1.0))).fact("left"))
    }

    @Test
    fun `percentage jumps contribute neither distance nor time but short forward reads count`() {
        val normal = visit.copy(toPercent = 0.15)
        val short = figureSession(start + FullHour, 1).copy(
            durationMillis = 5_000L, endedAtEpochMillis = start + FullHour + 5_000L, fromPercent = 0.15, toPercent = 0.95,
        )
        val log = model(book(normal, short))
        assertEquals("10% an hour", log.fact("pace"))
        assertEquals("30 min", log.fact("left"))
        val almost = normal.copy(durationMillis = 30 * TestMinute - short.durationMillis)
        assertNull(model(book(almost, short)).fact("pace"))
        assertEquals("12% an hour", model(book(almost, short.copy(toPercent = 0.16))).fact("pace"))
    }

    @Test
    fun `stationary or backward pages veto forward percentages only for sitting pace`() {
        val comic = visit.copy(
            format = FormatType.CBZ, itemKind = ReadableItemKind.COMIC, mediaType = JournalMediaType.COMIC,
            fromPage = 30, toPage = 30, pageCount = 100, fromPercent = 0.3, toPercent = 0.30000001,
        )
        assertNull(model(book(comic)).fact("pace"))
        val backwards = comic.copy(toPage = 29, toPercent = 0.4)
        assertNull(model(book(backwards)).fact("pace"))
        assertNull(model(book(visit.copy(fromPage = 2, toPage = 2))).fact("pace"))
        assertNull(model(book(visit.copy(fromPage = 2, toPage = 1, pageCount = 190))).fact("pace"))
        assertEquals(10, backwards.positivePageDelta())
        assertEquals(10, finish.copy(fromPage = 30, toPage = 29, fromPercent = 0.3, toPercent = 0.4, pageCount = 100).positivePageDelta())
    }

    @Test
    fun `comic pages give pace and position even without a percent`() {
        val first = figureSession(start, 30).copy(
            format = FormatType.CBZ, itemKind = ReadableItemKind.COMIC, mediaType = JournalMediaType.COMIC,
            fromPage = 1, toPage = 20, pageCount = 100,
        )
        val second = first.copy(
            id = "again", fromPage = 20, toPage = 39, pageCount = null,
            startedAtEpochMillis = start + FullHour, endedAtEpochMillis = start + FullHour + 30 * TestMinute,
        )
        val log = model(book(second, first))
        assertEquals("38 p/h", log.fact("pace"))
        assertEquals("1 h 36 min", log.fact("left"))
        assertEquals("today · 39%", log.chart?.endLabel)
        assertEquals("Pages 20 to 39", log.rows.filterIsInstance<JournalDaysRow.Sitting>().first().line)
    }

    @Test
    fun `use an event page count and unrounded pace for the remaining time`() {
        val progress = visit.copy(fromPercent = 0.282, toPercent = 0.4)
        val event = figureEvent(start, JournalReadingEventType.CONTINUED).copy(pageCount = 160)
        val log = model(book(progress).copy(events = listOf(event)))
        assertEquals("38 p/h", log.fact("pace"))
        assertEquals("2 h 32 min", log.fact("left"))
    }

    @Test
    fun `entry counts joined sittings and active time only`() {
        val first = journalDate("2026-12-29", 8)
        val sessions = List(10) { figureSession(first + it * FullHour, 30) }
        val tail = listOf(figureSession(first + 10 * FullHour, 40), figureSession(first + 10 * FullHour + 45 * TestMinute, 32))
        val summary = book().copy(sessions = sessions + tail)
        assertEquals("11 sittings · 6 h 12 min · last read today", readingLogLine(summary, now))
        assertEquals("6 h 12 min", model(summary).fact("so far"))
        assertEquals("1 sitting · 30 min · last read 10 Dec", readingLogLine(book(visit), now))
        val yesterday = figureSession(journalDate("2026-12-28", 22), 30)
        assertEquals("1 sitting · 30 min · last read yesterday", readingLogLine(book(yesterday), now))
        assertNull(readingLogLine(book().copy(events = listOf(finish)), now))
        assertNull(readingLogLine(book(figureSession(start, 0)), now))
        assertNull(journalReadingLog(book(), now))
    }

    @Test
    fun `chart marks five dates apart but not four and uses the sitting end times`() {
        val middle = figureSession(journalDate("2026-12-14", 10), 20).copy(toPercent = 0.25)
        val last = figureSession(journalDate("2026-12-19", 11), 30).copy(toPercent = 0.34)
        assertTrue(checkNotNull(model(book(visit, middle)).chart).gaps.isEmpty())
        val chart = checkNotNull(model(book(last, visit, middle)).chart)
        assertEquals(start, chart.start)
        assertEquals(now, chart.end)
        assertEquals(listOf(visit, middle, last).map { it.endedAtEpochMillis }, chart.points.map { it.at })
        assertEquals(listOf(0.2, 0.25, 0.34), chart.points.map { it.share })
        assertEquals("10 Dec", chart.firstLabel)
        assertEquals("today · 34%", chart.endLabel)
        assertEquals(middle.endedAtEpochMillis, chart.gaps.single().start)
        assertEquals(last.startedAtEpochMillis, chart.gaps.single().end)
        assertTrue(chart.description.contains("4 days without reading"))
        assertNull(model(book(visit, middle.copy(toPercent = null))).chart)
    }

    @Test
    fun `the line spans known places only with unknown readings before between and after them`() {
        val first = figureSession(journalDate("2026-12-08"), 10).copy(toPercent = 0.2)
        val last = figureSession(journalDate("2026-12-16"), 10).copy(toPercent = 0.4)
        val log = model(book(
            figureSession(journalDate("2026-12-01"), 10), first, visit.copy(toPercent = null), last,
            figureSession(journalDate("2026-12-29"), 10),
        ))
        val chart = checkNotNull(log.chart)
        assertEquals(listOf(first, last).map { it.endedAtEpochMillis }, chart.points.map { it.at })
        assertEquals(first.endedAtEpochMillis, chart.start)
        assertEquals(last.endedAtEpochMillis, chart.end)
        assertEquals("8 Dec", chart.firstLabel)
        assertEquals("16 Dec · 40%", chart.endLabel)
        assertTrue(chart.description.startsWith("Reading progress from 8 Dec, 20% to 40% on 16 Dec."))
        assertEquals(visit.endedAtEpochMillis, chart.gaps.single().start)
        assertEquals(3, log.rows.count { it is JournalDaysRow.Gap })
        assertNull(log.fact("left"))
    }

    @Test
    fun `overnight gaps start on the ending day and the longest gets the caption`() {
        val overnight = figureSession(journalDate("2026-12-01", 23, 50), 25).copy(toPercent = 0.1)
        val next = figureSession(journalDate("2026-12-06"), 15).copy(toPercent = 0.2)
        val later = figureSession(journalDate("2026-12-11"), 15).copy(toPercent = 0.3)
        val last = figureSession(journalDate("2026-12-19"), 15).copy(toPercent = 0.4)
        val log = model(book(overnight, next, later, last))
        val chart = checkNotNull(log.chart)
        assertEquals(listOf(4L, 7L), chart.gaps.map { it.emptyDays })
        assertEquals(later.endedAtEpochMillis, chart.longest?.start)
        assertTrue(chart.description.contains("2 breaks. The longest was 7 days without reading between 11 Dec and 19 Dec."))
        val labels = log.rows.filterIsInstance<JournalDaysRow.Gap>().map { it.label }
        assertEquals(listOf("7 days without reading", "4 days without reading"), labels)
    }

    @Test
    fun `unfinished progress stays below a hundred and a zero estimate steps aside`() {
        val first = visit.copy(fromPercent = null, toPercent = 0.99)
        val last = figureSession(start + FullHour, 30).copy(fromPercent = 0.99, toPercent = 0.996)
        val log = model(book(first, last))
        assertEquals("today · 99%", log.chart?.endLabel)
        assertTrue(checkNotNull(log.chart).description.contains("to 99% today."))
        assertEquals("20 min", log.fact("left"))
        assertNull(log.rows.filterIsInstance<JournalDaysRow.Sitting>().first().line)
        val full = book(first, last.copy(toPercent = 1.0))
        val done = model(full.copy(events = listOf(finish)))
        assertEquals("99% to 100%", done.rows.filterIsInstance<JournalDaysRow.Sitting>().first().line)
        assertNull(model(book(first, last.copy(toPercent = 0.999999999999))).fact("left"))
        assertEquals("today · 99%", model(full).chart?.endLabel)
    }

    @Test
    fun `chart fits the observed range with padding and a five point minimum window`() {
        val first = visit.copy(toPercent = 0.08)
        val last = figureSession(journalDate("2026-12-12"), 30).copy(toPercent = 0.34)
        val chart = checkNotNull(model(book(first, last)).chart)
        assertEquals(0.05f, chart.level(0.08), 0.001f)
        assertEquals(0.95f, chart.level(0.34), 0.001f)
        val narrow = checkNotNull(model(book(first, last.copy(toPercent = 0.09))).chart)
        assertEquals(0.18f, narrow.level(0.09) - narrow.level(0.08), 0.001f)
        val flat = checkNotNull(model(book(first, last.copy(toPercent = 0.08))).chart)
        assertEquals(0.5f, flat.level(0.08), 0.001f)
        val done = checkNotNull(model(book(first, last).copy(events = listOf(finish))).chart)
        assertEquals(0.95f, done.level(done.points.last().share), 0.001f)
        assertEquals(JournalLogPoint(finish.occurredAtEpochMillis, 1.0), done.points.last())
    }

    @Test
    fun `a joined sitting keeps its start day and the last position after midnight`() {
        val before = figureSession(journalDate("2026-12-28", 23, 45), 10).copy(fromPercent = 0.1, toPercent = 0.15)
        val after = figureSession(journalDate("2026-12-29", 0, 3), 20).copy(fromPercent = 0.15, toPercent = 0.2)
        val summary = book(after, before)
        val log = model(summary)
        assertEquals("1 sitting · 30 min · last read today", readingLogLine(summary, now))
        assertEquals("Yesterday", (log.rows.first() as JournalDaysRow.Day).label)
        assertEquals("10% to 20%", (log.rows.last() as JournalDaysRow.Sitting).line)
        assertEquals("20% an hour", log.fact("pace"))
        assertNull(log.chart)
    }

    @Test
    fun `one book uses Days rows newest first with full day totals and gap lines`() {
        val today = figureSession(journalDate("2026-12-29", 23, 10), 41).copy(fromPercent = 0.31, toPercent = 0.34)
        val back = figureSession(journalDate("2026-12-29", 8, 20), 53).copy(fromPercent = 0.33, toPercent = 0.31)
        val yesterday = figureSession(journalDate("2026-12-28", 22, 40), 38)
        val older = figureSession(journalDate("2026-12-23", 21), 15)
        val rows = model(book(older, today, back, yesterday)).rows
        val days = rows.filterIsInstance<JournalDaysRow.Day>()
        assertEquals(listOf("Today", "Yesterday", "Wednesday 23 December"), days.map { it.label })
        assertEquals(listOf("1 h 34 min", "38 min", "15 min"), days.map { it.duration })
        assertEquals("4 days without reading", (rows[5] as JournalDaysRow.Gap).label)
        val sittings = rows.filterIsInstance<JournalDaysRow.Sitting>()
        assertEquals(listOf("23:10", "08:20", "22:40", "21:00"), sittings.map { it.time })
        assertEquals(listOf("31% to 34%", "Went back", null, null), sittings.map { it.line })
        assertEquals("41 min", sittings.first().duration)
        assertEquals(rows.size, rows.map { it.key }.distinct().size)
    }

    @Test
    fun `the eighth sitting can split a day without cutting its total or repeating a row`() {
        val sessions = List(300) { figureSession(journalDate("2026-12-29", 3) - it * FullHour, 15) }
        val log = model(book().copy(sessions = sessions))
        val days = log.preview.filterIsInstance<JournalDaysRow.Day>()
        assertEquals(listOf("Today", "Yesterday"), days.map { it.label })
        assertEquals(listOf("1 h 0 min", "6 h 0 min"), days.map { it.duration })
        assertEquals(8, log.preview.count { it is JournalDaysRow.Sitting })
        assertEquals("20:00", (log.preview.last() as JournalDaysRow.Sitting).time)
        assertEquals("19:00", (log.rows[log.preview.size] as JournalDaysRow.Sitting).time)
        assertEquals("Show earlier · 292", log.earlier)
        assertEquals(300, log.rows.filterIsInstance<JournalDaysRow.Sitting>().distinctBy { it.key }.size)
    }

    @Test
    fun `preview counts only sittings and stops before the next heading or gap`() {
        val recent = List(8) { figureSession(journalDate("2026-12-29", it), 15) }
        val older = List(42) { figureSession(start + it * FullHour, 15) }
        val log = model(book().copy(sessions = older + recent))
        assertEquals(9, log.preview.size)
        assertEquals(8, log.preview.count { it is JournalDaysRow.Sitting })
        assertTrue(log.preview.last() is JournalDaysRow.Sitting)
        assertTrue(log.rows[log.preview.size] is JournalDaysRow.Gap)
        assertEquals("Show earlier · 42", log.earlier)
        assertEquals(50, log.rows.count { it is JournalDaysRow.Sitting })
        assertNull(model(book().copy(sessions = recent)).earlier)
    }

    private fun book(vararg sessions: JournalReadingSession) = JournalItemSummary(
        item = (sessions.firstOrNull() ?: visit).toItemRef(), events = emptyList(), sessions = sessions.toList(), entry = null,
    )

    private fun model(summary: JournalItemSummary) = checkNotNull(journalReadingLog(summary, now))

    private fun JournalReadingLogModel.fact(name: String) = facts.singleOrNull { it.name == name }?.value
}
