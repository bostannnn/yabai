package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalReadReviewTest {
    private val morning = journalDate("2026-01-01", 9)
    private val first = figureSession(morning, 30)
    private val finish = figureEvent(first.endedAtEpochMillis, JournalReadingEventType.FINISHED)
    private val restart = figureSession(morning + 35 * TestMinute, 20).copy(fromPercent = 0.0, toPercent = 0.1)
    private val now = journalDate("2026-01-21", 14)

    @Test
    fun quickReread() {
        val again = figureEvent(restart.endedAtEpochMillis, JournalReadingEventType.FINISHED).copy(fromPercent = 0.0)
        for (events in listOf(listOf(finish), listOf(again, finish))) {
            val snapshot = history(events, listOf(restart, first))
            val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), now))
            assertEquals(events.size == 2, log.finished)
            assertEquals("20 min", log.facts.first().value)
            assertTrue(log.rows.filterIsInstance<JournalDaysRow.EarlierRead>().single().label.endsWith("30 min"))
            val rows = days(snapshot)
            assertEquals(listOf("20 min", "30 min"), rows.filterIsInstance<JournalDaysRow.Sitting>().map { it.duration })
            for (list in listOf(rows, log.rows)) {
                val marks = list.filterIsInstance<JournalDaysRow.Mark>().filter { it.finished }
                assertNull(marks.single { it.key == "finish:${finish.id}" }.rating)
                if (events.size == 2) assertEquals(8, marks.single { it.key == "finish:${again.id}" }.rating)
            }
        }
    }

    @Test
    fun untimedRestart() {
        val trace = figureEvent(morning + 10 * FullHour, JournalReadingEventType.CONTINUED).copy(
            fromPage = null, toPage = null, toPercent = 0.02,
        )
        val snapshot = history(listOf(trace, finish), listOf(first))
        val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), now))
        assertEquals("Reading", log.state)
        assertEquals("Reached 2%", log.rows.filterIsInstance<JournalDaysRow.Trace>().single().line)
        assertNull(days(snapshot).filterIsInstance<JournalDaysRow.Mark>().single { it.finished }.rating)
    }

    @Test
    fun latestPosition() {
        val timed = figureSession(morning, 60).copy(fromPercent = 0.0, toPercent = 0.2)
        for (day in listOf("2026-01-01", "2026-01-02")) {
            val trace = figureEvent(journalDate(day, 18), JournalReadingEventType.CONTINUED)
                .copy(fromPage = null, toPage = null, toPercent = 0.8)
            val summary = history(listOf(trace), listOf(timed)).itemSummaries.single()
            val log = checkNotNull(journalReadingLog(summary, now))
            assertEquals("20% an hour", log.facts.single { it.name == "pace" }.value)
            assertEquals("1 h", log.facts.single { it.name == "left" }.value)
            assertEquals(0.8, log.chart?.points?.last()?.share)
            assertTrue(checkNotNull(readingLogLine(summary, now)).endsWith(formatShortDate(trace.occurredAtEpochMillis)))
        }
    }

    @Test
    fun epubPace() {
        val timed = figureSession(morning, 60).copy(fromPercent = 0.1, toPercent = 0.2, pageCount = 1000)
        val catalog = timed.toItemRef().toReadableItem().copy(pageCount = 200)
        val summary = history(emptyList(), listOf(timed)).itemSummaries.single().copy(catalogItem = catalog)
        assertEquals("20 p/h", journalReadingLog(summary, now)!!.facts.single { it.name == "pace" }.value)
    }

    @Test
    fun tiedAttempts() {
        val midnight = journalDate("2026-01-02")
        val attempts = listOf("a", "z").map {
            finish.copy(id = it, remoteEventId = it, sourceType = SourceType.BOOKORBIT, occurredAtEpochMillis = midnight)
        }
        for (events in listOf(attempts, attempts.reversed())) {
            val snapshot = history(events, listOf(first.copy(sourceType = SourceType.BOOKORBIT)))
            val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), now))
            val finishes = days(snapshot).filterIsInstance<JournalDaysRow.Finish>().map { it.mark }
            for (marks in listOf(finishes, log.rows.filterIsInstance<JournalDaysRow.Mark>())) {
                assertEquals(2, marks.size)
                assertEquals("finish:z", marks.single { it.rating == 8 }.key)
            }
        }
    }

    @Test
    fun untimedGaps() {
        val trace = figureEvent(journalDate("2026-01-11"), JournalReadingEventType.CONTINUED).copy(toPercent = 0.5)
        val sessions = listOf(first.copy(toPercent = 0.2), figureSession(now, 10).copy(toPercent = 0.7))
        val log = checkNotNull(journalReadingLog(history(listOf(trace), sessions).itemSummaries.single(), now))
        assertEquals(listOf(9L, 9L), log.chart?.gaps?.map { it.emptyDays })
        assertEquals(List(2) { "9 days without reading" }, log.rows.filterIsInstance<JournalDaysRow.Gap>().map { it.label })
    }

    @Test
    fun indexedOvernights() {
        val sessions = List(1_000) { figureSession(journalDate("2026-01-01", 23, 50) + it * 24 * FullHour, 30) }
        val events = sessions.map { figureEvent(it.endedAtEpochMillis, JournalReadingEventType.CONTINUED) }
        val reading = countedReading(events.reversed(), sessions)
        assertEquals(sessions.map { localDateKey(it.startedAtEpochMillis) }, reading.events.map { it.localDayKey() })
        var lookups = 0
        val visits = object : AbstractList<JournalSitting>() {
            override val size = reading.sittings.size
            override fun get(index: Int): JournalSitting {
                lookups++
                return reading.sittings[index]
            }
        }
        for (event in events) assertEquals(event.occurredAtEpochMillis, visits.visitAt(event.occurredAtEpochMillis)?.endedAtEpochMillis)
        assertTrue("At most ten comparisons plus the candidate per observation", lookups <= 11 * events.size)
    }

    @Test
    fun independentFinish() {
        val early = first.copy(fromPercent = 0.9, toPercent = 1.0, pageCount = 100)
        val later = finish.copy(occurredAtEpochMillis = now, fromPage = 95, toPage = 100)
        val snapshot = history(listOf(later), listOf(early))
        val overview = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
        assertEquals(listOf(10, 5), overview.activityDays.map { it.pagesRead })
        val log = checkNotNull(journalReadingLog(snapshot.itemSummaries.single(), now))
        val line = log.rows.filterIsInstance<JournalDaysRow.Sitting>().single().line
        assertEquals("90% to 100%", line)
        assertEquals(line, days(snapshot).filterIsInstance<JournalDaysRow.Sitting>().single().line)
    }

    private fun history(events: List<JournalReadingEvent>, sessions: List<JournalReadingSession>): JournalSnapshot {
        val rating = (events.firstOrNull() ?: finish).toItemRef().toJournalEntry(8, "", now, now)
        return JournalStateComputer { now }.snapshot(events, sessions, listOf(rating))
    }

    private fun days(snapshot: JournalSnapshot) =
        journalDays(computePeriodOverview(snapshot, JournalPeriod.MONTH, now), snapshot, now)
}
