package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.feature.journal.JournalStateComputer
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import java.time.LocalDate
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BookOrbitFinishMappingTest {
    private val item = orbitItem().copy(pageCount = 300)
    private val day = LocalDate.of(2025, 3, 13)
    private val noon = day.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant()
    private val journal = JournalStateComputer { noon.toEpochMilli() }

    private fun finish(id: Long) = BookOrbitReadingAttempt(id = id, endedOn = day.toString(), outcome = "completed")

    @Test
    fun statusOnlyFinishCannotExtendASittingPastTheRecordedThreshold() {
        val comic = item.copy(format = FormatType.CBZ, pageCount = 100)
        val remote = listOf(BookOrbitSession(
            id = 1, bookId = comic.bookId, bookFileId = comic.fileId, attemptId = 7, durationSeconds = 600,
            startedAt = noon.minusSeconds(600).toString(), endedAt = noon.toString(),
            progressFrom = 80.0, endProgress = 90.0,
        ))
        val sessions = comic.orbitSessions(remote, emptyList(), mapOf(comic.fileId to 100))
        val events = comic.orbitEvents(listOf(finish(7)), null, sessions, remote)
        assertNull(events.single().toPage)
        assertNull(events.single().toPercent)
        assertEquals(10, journal.snapshot(events, sessions, emptyList()).monthStats.pagesRead)
    }

    @Test
    fun sameDayDateOnlyStartCannotReopenItsOwnFinish() {
        val attempt = finish(7).copy(startedOn = day.toString())
        val events = item.orbitEvents(listOf(attempt), null, emptyList(), emptyList())
        assertEquals(FINISHED, events.single().eventType)
        val midnight = day.atStartOfDay(ZoneId.systemDefault()).toInstant()
        val remote = listOf(BookOrbitSession(
            id = 1, attemptId = 7, bookId = item.bookId, durationSeconds = 1,
            startedAt = midnight.minusSeconds(1).toString(), endedAt = midnight.toString(),
        ))
        val tied = item.orbitEvents(listOf(attempt), null, item.orbitSessions(remote, emptyList()), remote)
        assertEquals(2, tied.size)
        assertEquals(FINISHED, tied.sortedBy { it.id }.last().eventType)
    }

    @Test
    fun manualFinishCountsOnItsDayWithoutCreditingAnyPages() {
        val events = item.orbitEvents(listOf(finish(1)), null, emptyList(), emptyList())
        val snapshot = journal.snapshot(events, entries = emptyList())
        val event = snapshot.events.single()
        assertNull(event.fromPercent)
        assertNull(event.fromPage)
        assertEquals(day, event.occurredAtEpochMillis.localDay())
        assertEquals(FINISHED, event.eventType)
        assertEquals(1, snapshot.monthStats.booksFinished)
        assertEquals(0, snapshot.monthStats.pagesRead)
    }

    @Test
    fun sameDayAttemptsPreferTheirOwnSittingsThenUnlinkedSittings() {
        fun sitting(id: Long, attempt: Long?) = BookOrbitSession(
            id = id, attemptId = attempt, bookId = item.bookId, durationSeconds = 1,
            startedAt = noon.plusSeconds(id - 1).toString(), endedAt = noon.plusSeconds(id).toString(),
        )
        val remote = listOf(sitting(2, 1), sitting(1, 1), sitting(3, 2), sitting(4, null))
        val sessions = item.orbitSessions(remote, emptyList())
        val events = item.orbitEvents(listOf(finish(1), finish(2), finish(3)), null, sessions, remote)
        val snapshot = journal.snapshot(events, sessions, emptyList())
        val finishes = snapshot.events.filter { it.eventType == FINISHED }.associateBy { it.remoteEventId }
        assertEquals(noon.plusSeconds(2).toEpochMilli(), finishes["1"]?.occurredAtEpochMillis)
        assertEquals(noon.plusSeconds(3).toEpochMilli(), finishes["2"]?.occurredAtEpochMillis)
        assertEquals(noon.plusSeconds(4).toEpochMilli(), finishes["3"]?.occurredAtEpochMillis)
    }
}
