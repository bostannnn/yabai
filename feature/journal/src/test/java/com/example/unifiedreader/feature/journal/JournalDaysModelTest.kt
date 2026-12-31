package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalDaysModelTest {
    private val now = journalDate("2026-12-29", 23, 59)

    @Test
    fun `Days uses active milliseconds and keeps the full time on a start or finish`() {
        val start = now - FullHour
        for (seconds in listOf(9, 10, 59, 60, 119, 120)) {
            val millis = seconds * 1_000L
            val visit = figureSession(start, 5).copy(durationMillis = millis)
            val rows = days(listOf(visit))
            val expected = if (seconds < 60) "<1 min" else "${seconds / 60} min"
            val heading = rows.filterIsInstance<JournalDaysRow.Day>().single()
            assertEquals(expected, heading.duration)
            assertEquals("Started book", rows.filterIsInstance<JournalDaysRow.Mark>().single().label)
            val visits = rows.filterIsInstance<JournalDaysRow.Sitting>()
            if (seconds < 60) {
                assertTrue(visits.isEmpty())
                assertEquals("<1 min", formatJournalCellMinutes(millis))
                assertTrue(heading.day.cellDescription().contains("less than a minute"))
                val finish = figureEvent(visit.endedAtEpochMillis, JournalReadingEventType.FINISHED)
                val finished = days(listOf(visit), listOf(finish))
                assertEquals("Finished book", finished.filterIsInstance<JournalDaysRow.Finish>().single().description)
            } else {
                assertEquals(expected, visits.single().duration)
            }
        }
    }

    @Test
    fun `hidden sitting suppresses its trace and empty month but calendar and log still open`() {
        val start = journalDate("2026-12-28", 8)
        val short = figureSession(start, 1).copy(durationMillis = 59_999L)
        val prior = figureEvent(journalDate("2025-11-30"), JournalReadingEventType.STARTED)
        val movement = figureEvent(start, JournalReadingEventType.CONTINUED).copy(toPercent = 0.02)
        val events = listOf(prior, movement)
        assertTrue(days(listOf(short), events, period = JournalPeriod.YEAR).isEmpty())
        val snapshot = JournalStateComputer { now }.snapshot(events, listOf(short), emptyList())
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
        val day = checkNotNull(month.activityDays.single().calendarActivity())
        val rows = journalDays(month, snapshot, now)
        assertTrue(rows.isEmpty())
        var opened: JournalActivityDay? = null
        rows.dayIndices().selectDay(day, { opened = it }) { error("No row to scroll to") }
        assertEquals(day, opened)
        val sheet = checkNotNull(JournalSheetPage.Day(day.localDayKey).resolve(month))
        assertEquals(59_999L, sheet.entries.single().readingMillis)
        val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), now))
        val row = log.rows.filterIsInstance<JournalDaysRow.Sitting>().single()
        assertEquals("<1 min", log.facts.first().value)
        assertEquals("<1 min", row.duration)
        assertTrue(row.description.endsWith("less than a minute"))
        val remote = movement.copy(id = "remote", itemId = "other", sourceType = SourceType.KAVITA, toPercent = 0.34)
        val traces = days(listOf(short), events + remote).filterIsInstance<JournalDaysRow.Trace>()
        assertEquals("Reached 34%", traces.single().line)
    }

    @Test
    fun `days and sittings run backwards with local dates and the whole daily total`() {
        val sessions = listOf(
            figureSession(journalDate("2026-12-28", 22), 46),
            figureSession(journalDate("2026-12-29", 8, 20), 53),
            figureSession(journalDate("2026-12-27", 14), 160),
            figureSession(journalDate("2026-12-29", 23, 10), 41),
            figureSession(journalDate("2026-12-29", 13, 5), 18, "comic"),
        )
        val rows = days(sessions)
        val headings = rows.filterIsInstance<JournalDaysRow.Day>()
        assertEquals(listOf("Today, Tuesday 29", "Yesterday, Monday 28", "Sunday 27"), headings.map { it.label })
        assertEquals(listOf("1 h 52 min", "46 min", "2 h 40 min"), headings.map { it.duration })
        assertEquals(listOf("23:10", "13:05", "08:20", "22:00", "14:00"), rows.filterIsInstance<JournalDaysRow.Sitting>().map { it.time })
        assertEquals(rows.size, rows.map { it.key }.distinct().size)
        assertEquals(rows.map { it.key }, days(sessions.reversed()).map { it.key })
        assertTrue(rows.none { it is JournalDaysRow.Month })
    }

    @Test
    fun `a hidden overnight sitting cannot leave a trace or an empty heading across midnight`() {
        val start = journalDate("2026-12-28", 23, 59)
        val session = figureSession(start, 2).copy(durationMillis = 59_000L)
        val prior = figureEvent(journalDate("2026-11-30"), JournalReadingEventType.STARTED)
        val moved = figureEvent(start + TestMinute, JournalReadingEventType.CONTINUED).copy(toPercent = 0.02)
        assertTrue(days(listOf(session), listOf(prior, moved)).isEmpty())
    }

    @Test
    fun `an overnight sitting counts in full under its start and leaves no empty heading`() {
        val session = figureSession(journalDate("2026-12-08", 23, 30), 95)
        val rows = days(listOf(session))
        val heading = rows.filterIsInstance<JournalDaysRow.Day>().single()
        assertEquals("Tuesday 8", heading.label)
        assertEquals("1 h 35 min", heading.duration)
        val sitting = rows.filterIsInstance<JournalDaysRow.Sitting>().single()
        assertEquals("23:30", sitting.time)
        assertEquals(heading.duration, sitting.duration)
        assertTrue(days(listOf(figureSession(journalDate("2026-11-30", 23, 55), 15))).isEmpty())
        val finish = figureEvent(session.endedAtEpochMillis, JournalReadingEventType.FINISHED)
        val marked = days(listOf(session), listOf(finish))
        assertEquals("Wednesday 9", (marked.first() as JournalDaysRow.Day).label)
        assertNull((marked.first() as JournalDaysRow.Day).duration)
        assertEquals("Finished book", (marked[1] as JournalDaysRow.Finish).description)
    }

    @Test
    fun `a same day finish hides only that books start`() {
        val morning = journalDate("2026-12-29", 9)
        val sessions = listOf(figureSession(morning, 30), figureSession(morning + FullHour, 10, "other"))
        val start = figureEvent(morning, JournalReadingEventType.STARTED)
        val finish = figureEvent(morning + 29 * TestMinute, JournalReadingEventType.FINISHED)
        val marks = days(sessions, listOf(start, finish)).filterIsInstance<JournalDaysRow.Mark>()
        assertEquals(listOf("Started other", "Finished book"), marks.map { it.label })
    }

    @Test
    fun `show book percentages and prefer comic pages when both are known`() {
        val book = figureSession(journalDate("2026-12-29", 23, 10), 41, "The Lantern Road")
            .copy(fromPercent = 0.31, toPercent = 0.34, fromPage = 1, toPage = 24)
        val comic = book.copy(itemKind = ReadableItemKind.COMIC, mediaType = JournalMediaType.COMIC)
        assertEquals("31% to 34%", sitting(book).line)
        assertNull(sitting(book.copy(toPercent = 0.311)).line)
        assertEquals("23:10, The Lantern Road, 31% to 34%, 41 minutes", sitting(book).description)
        assertEquals("Pages 1 to 24", sitting(comic).line)
        assertEquals("31% to 34%", sitting(comic.copy(toPage = null)).line)
        assertEquals("Went back", sitting(comic.copy(toPage = 1, fromPage = 9)).line)
        assertNull(sitting(book.copy(fromPercent = null, toPercent = null, fromPage = 30)).line)
    }

    @Test
    fun `went back takes precedence and two minutes is no longer brief`() {
        val quick = figureSession(journalDate("2026-12-29", 9), 1).copy(fromPercent = 0.5, toPercent = 0.5)
        assertEquals("Opened briefly", sitting(quick).line)
        assertEquals("Went back", sitting(quick.copy(toPercent = 0.45)).line)
        val still = quick.copy(endedAtEpochMillis = quick.startedAtEpochMillis + 2 * TestMinute, durationMillis = 2 * TestMinute)
        assertNull(sitting(still).line)
        assertNull(sitting(quick.copy(fromPercent = null)).line)
        assertEquals("09:00, book, 2 minutes", sitting(still).description)
    }

    @Test
    fun `a finish followed by another read stays on its sitting without stars`() {
        val start = journalDate("2026-12-29", 9)
        val sessions = listOf(figureSession(start, 15), figureSession(start + FullHour, 10))
        val finish = figureEvent(start + 15 * TestMinute, JournalReadingEventType.FINISHED)
        val rating = finish.toItemRef().toJournalEntry(9, "", now, now)
        for (entries in listOf(emptyList(), listOf(rating))) {
            val rows = days(sessions, listOf(finish), entries)
            val mark = rows.filterIsInstance<JournalDaysRow.Mark>().single { it.finished }
            assertEquals("Finished book", mark.label)
            assertNull(mark.rating)
            assertEquals("09:00", (rows[rows.indexOf(mark) - 1] as JournalDaysRow.Sitting).time)
        }
    }

    @Test
    fun `standalone finish has a cover row without time or a day read`() {
        val finish = figureEvent(now, JournalReadingEventType.FINISHED)
        val earlier = figureSession(journalDate("2026-11-28"), 15)
        val entry = finish.toItemRef().toJournalEntry(8, "", now, now)
        for (sessions in listOf(emptyList(), listOf(earlier))) {
            val rows = days(sessions, listOf(finish), listOf(entry))
            assertEquals(2, rows.size)
            val day = rows.first() as JournalDaysRow.Day
            assertNull(day.duration)
            assertEquals(0, day.day.heatValue)
            val row = rows.last() as JournalDaysRow.Finish
            assertEquals(finish.itemId, row.summary.item.itemId)
            assertEquals("finish:${finish.id}", row.key)
            assertEquals("Finished book, Rated 4.0", row.description)
        }
    }

    @Test
    fun `same book sitting keeps the finish as a small mark immediately below it`() {
        val visit = figureSession(now - FullHour, 10)
        val rows = days(listOf(visit), listOf(figureEvent(now, JournalReadingEventType.FINISHED)))
        assertEquals(3, rows.size)
        assertTrue(rows[1] is JournalDaysRow.Sitting)
        assertEquals("Finished book", (rows[2] as JournalDaysRow.Mark).label)
    }

    @Test
    fun `a sitting for another book leaves the finish in its own cover row`() {
        val visit = figureSession(now - FullHour, 10, "other")
        val rows = days(listOf(visit), listOf(figureEvent(now, JournalReadingEventType.FINISHED)))
        assertEquals("10 min", (rows.first() as JournalDaysRow.Day).duration)
        assertEquals("Finished book", (rows[1] as JournalDaysRow.Finish).description)
        assertEquals("other", (rows[2] as JournalDaysRow.Sitting).title)
        assertEquals("Started other", rows.filterIsInstance<JournalDaysRow.Mark>().single().label)
    }

    @Test
    fun `a same title sitting from another source cannot claim a finish`() {
        val visit = figureSession(now - FullHour, 10)
        for (source in SourceType.entries) {
            val finish = figureEvent(now, JournalReadingEventType.FINISHED).copy(itemId = "copy", sourceType = source)
            val other = if (source == SourceType.LOCAL) SourceType.KAVITA else SourceType.LOCAL
            val rows = days(listOf(visit.copy(sourceType = other)), listOf(finish))
            val row = rows.filterIsInstance<JournalDaysRow.Finish>().single()
            assertEquals(source, row.summary.item.sourceType)
            assertEquals(finish.itemId, row.summary.item.itemId)
        }
    }

    @Test
    fun `an explicit start wins otherwise the earliest event or session wins across periods`() {
        val morning = journalDate("2026-12-28", 8)
        val visit = figureSession(morning, 20)
        val progress = figureEvent(morning - FullHour, JournalReadingEventType.CONTINUED)
        val start = figureEvent(now, JournalReadingEventType.STARTED)
        val explicit = days(listOf(visit), listOf(progress, start))
        assertEquals("Started book", (explicit[1] as JournalDaysRow.Mark).label)
        assertEquals(1, explicit.filterIsInstance<JournalDaysRow.Mark>().size)
        val fallback = days(listOf(visit), listOf(figureEvent(journalDate("2026-12-27"), JournalReadingEventType.CONTINUED)))
        assertEquals("Started book", fallback.filterIsInstance<JournalDaysRow.Mark>().single().label)
        assertEquals("Sunday 27", (fallback[fallback.lastIndex - 2] as JournalDaysRow.Day).label)
        assertEquals("Started book", (days(listOf(visit)).last() as JournalDaysRow.Mark).label)
        val prior = figureEvent(journalDate("2026-11-30"), JournalReadingEventType.STARTED)
        assertTrue(days(listOf(visit), listOf(prior)).none { it is JournalDaysRow.Mark })
    }

    @Test
    fun `a coalesced start at the evening visit belongs to the first sitting that day`() {
        val morning = figureSession(journalDate("2026-12-29", 9), 15)
        val evening = figureSession(journalDate("2026-12-29", 20), 15)
        val start = figureEvent(evening.endedAtEpochMillis, JournalReadingEventType.STARTED)
        val rows = days(listOf(evening, morning), listOf(start))
        val mark = rows.filterIsInstance<JournalDaysRow.Mark>().single()
        assertEquals("Started book", mark.label)
        assertEquals("09:00", (rows[rows.indexOf(mark) - 1] as JournalDaysRow.Sitting).time)
    }

    @Test
    fun `an overnight finish stays compact under a reopening on its finish date`() {
        val overnight = figureSession(journalDate("2026-12-28", 23, 55), 15)
        val finish = figureEvent(journalDate("2026-12-29", 0, 8), JournalReadingEventType.FINISHED)
        val later = figureSession(journalDate("2026-12-29", 18), 10)
        val rows = days(listOf(overnight, later), listOf(finish))
        assertEquals("Today, Tuesday 29", (rows.first() as JournalDaysRow.Day).label)
        assertEquals("18:00", (rows[1] as JournalDaysRow.Sitting).time)
        assertEquals("Finished book", (rows[2] as JournalDaysRow.Mark).label)
        assertEquals("Yesterday, Monday 28", (rows[3] as JournalDaysRow.Day).label)
        assertEquals("23:55", (rows[4] as JournalDaysRow.Sitting).time)
        assertEquals("Started book", (rows.last() as JournalDaysRow.Mark).label)
    }

    @Test
    fun `only a genuine reread gets a second finish and each mark has its own date and key`() {
        val start = figureEvent(journalDate("2026-12-25"), JournalReadingEventType.STARTED)
        val first = figureEvent(journalDate("2026-12-26"), JournalReadingEventType.FINISHED)
        val restart = figureEvent(journalDate("2026-12-27"), JournalReadingEventType.CONTINUED).copy(toPercent = 0.05)
        val last = figureEvent(journalDate("2026-12-28"), JournalReadingEventType.FINISHED).copy(fromPercent = 0.95)
        val once = listOf("Saturday 26" to "Finished book", "Friday 25" to "Started book")
        val twice = listOf("Yesterday, Monday 28" to "Finished book") + once
        assertEquals(twice, datedMarks(days(emptyList(), listOf(start, first, restart, last))))
        assertEquals(once, datedMarks(days(emptyList(), listOf(start, first, last))))
    }

    private fun datedMarks(rows: List<JournalDaysRow>): List<Pair<String, String>> {
        assertEquals(rows.size, rows.map { it.key }.distinct().size)
        var day = ""
        return rows.mapNotNull { row ->
            if (row is JournalDaysRow.Day) day = row.label
            when (row) {
                is JournalDaysRow.Mark -> day to row.label
                is JournalDaysRow.Finish -> day to row.mark.label
                else -> null
            }
        }
    }

    @Test
    fun `no days rows until item summaries and normalized finishes arrive`() {
        val first = figureEvent(now - FullHour, JournalReadingEventType.FINISHED)
        val events = listOf(first, figureEvent(now, JournalReadingEventType.FINISHED))
        val sessions = listOf(figureSession(now - 2 * FullHour, 10))
        val full = JournalStateComputer { now }.snapshot(events, sessions, emptyList())
        val loading = full.copy(events = events, itemSummaries = emptyList())
        assertTrue(journalDays(computePeriodOverview(loading, JournalPeriod.MONTH, now), loading, now).isEmpty())
        assertEquals(1, days(sessions, events).filterIsInstance<JournalDaysRow.Mark>().count { it.finished })
    }

    @Test
    fun `catalogue and saved comic names identify the volume throughout Days`() {
        val sessions = (1..2).map { volume ->
            figureSession(now - volume * FullHour, 15, "issue-$volume").copy(
                itemKind = ReadableItemKind.COMIC, format = FormatType.CBZ, mediaType = JournalMediaType.COMIC,
            )
        }
        val catalog = sessions.associate { session ->
            session.itemId to ReadableItem(
                id = session.itemId, title = session.itemTitle, format = session.format,
                sourceType = session.sourceType, libraryId = session.libraryId,
                comicMetadata = ComicMetadata(series = "Star Courier", issueTitle = "Volume " + session.itemId.last()),
            )
        }
        val events = sessions.map {
            figureEvent(it.endedAtEpochMillis, JournalReadingEventType.FINISHED).copy(itemId = it.itemId, itemKind = it.itemKind)
        }
        val full = JournalStateComputer { now }.snapshot(events, sessions, emptyList(), catalog)
        val saved = full.copy(itemSummaries = full.itemSummaries.map { it.copy(catalogItem = null) })
        for (snapshot in listOf(full, saved)) {
            val rows = journalDays(computePeriodOverview(snapshot, JournalPeriod.MONTH, now), snapshot, now)
            val titles = listOf("Star Courier: Volume 1", "Star Courier: Volume 2")
            val visits = rows.filterIsInstance<JournalDaysRow.Sitting>()
            assertEquals(titles, visits.map { it.title })
            assertEquals(titles, visits.map { it.description.split(", ")[1] })
            val marks = rows.filterIsInstance<JournalDaysRow.Mark>()
            assertEquals(titles.map { "Finished $it" }, marks.map { it.label })
        }
    }

    @Test
    fun `only interior gaps of at least three empty calendar days get a line`() {
        val rows = days(listOf("2026-12-05", "2026-12-08", "2026-12-12").map { figureSession(journalDate(it), 15) })
        assertEquals("3 days without reading", rows.filterIsInstance<JournalDaysRow.Gap>().single().label)
        assertTrue(rows.first() is JournalDaysRow.Day)
        assertTrue(rows.last() !is JournalDaysRow.Gap)
        assertTrue(days(emptyList()).isEmpty())
    }

    @Test
    fun `year opens each represented month once and keeps gaps between months`() {
        val dates = listOf("2026-11-14", "2026-12-27", "2026-12-29")
        val rows = days(dates.map { figureSession(journalDate(it), 10) }, period = JournalPeriod.YEAR)
        assertEquals(listOf("December", "November"), rows.filterIsInstance<JournalDaysRow.Month>().map { it.label })
        val labels = rows.filterIsInstance<JournalDaysRow.Day>().map { it.label }
        assertEquals(listOf("Today, Tuesday 29 December", "Sunday 27 December", "Saturday 14 November"), labels)
        val gap = rows.filterIsInstance<JournalDaysRow.Gap>().single()
        assertEquals("42 days without reading", gap.label)
        assertEquals("November", (rows[rows.indexOf(gap) + 1] as JournalDaysRow.Month).label)
    }

    private fun sitting(session: JournalReadingSession) = days(listOf(session)).filterIsInstance<JournalDaysRow.Sitting>().single()

    private fun days(
        sessions: List<JournalReadingSession>,
        events: List<JournalReadingEvent> = emptyList(),
        entries: List<ItemJournalEntry> = emptyList(),
        period: JournalPeriod = JournalPeriod.MONTH,
    ): List<JournalDaysRow> {
        val snapshot = JournalStateComputer { now }.snapshot(events, sessions, entries)
        return journalDays(computePeriodOverview(snapshot, period, now), snapshot, now)
    }
}
