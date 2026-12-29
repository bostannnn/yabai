package com.example.unifiedreader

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
