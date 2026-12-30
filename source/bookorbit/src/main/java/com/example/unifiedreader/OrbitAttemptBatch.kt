package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import com.example.unifiedreader.journal.JournalReadingEventType.STARTED
import java.time.LocalDate

internal class OrbitAttemptBatch(
    private val rows: BookOrbitJournalStore,
    private val wanted: BookOrbitWantToRead?,
    private val api: BookOrbitApi,
    private val item: ReadableItem,
    private val journal: OrbitJournal,
    private val events: List<JournalReadingEvent>,
) {
    private val book = item.bookId
    private val claimed = events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toMutableSet()

    suspend fun reserve(event: JournalReadingEvent): Boolean {
        val receipt = rows.reconcileCompletion(api, book, event, claimed) ?: return false
        claimed.add(receipt)
        return true
    }

    // A missing completion receipt stops the batch. A skipped start does not.
    suspend fun send(event: JournalReadingEvent): Boolean {
        val day = event.occurredAtEpochMillis.localDay()
        val past = events.any {
            it.occurredAtEpochMillis > event.occurredAtEpochMillis && (it.eventType == FINISHED || it.eventType == STARTED)
        }
        val status = rows.forReading(book, api.catalog.getBook(book).readStatus)
        val newer = status.newerThan(event.occurredAtEpochMillis) && !journal.openedReread(status, event)
        if (event.eventType == FINISHED) return finish(event, day, status, newer, past)
        recordStatus(event, status, newer || past)
        return true
    }

    private suspend fun finish(
        event: JournalReadingEvent, day: LocalDate, status: BookOrbitReadStatus?, newer: Boolean, past: Boolean,
    ): Boolean {
        val match = api.confirmedAttempts(book).match(day, claimed)
        return when {
            match != null -> {
                claimed.add(match)
                rows.mark(event, match.toString(), clean = true)
                true
            }
            event.remoteEventId == "await" && !(newer && status?.status == BookOrbitStatus.UNREAD.value) -> false
            event.remoteEventId != ENTERED_FINISH_DATE || (newer && !past) -> {
                rows.mark(event, "superseded", clean = true)
                true
            }
            else -> createFinish(event, day)
        }
    }

    private suspend fun createFinish(event: JournalReadingEvent, day: LocalDate): Boolean {
        // Only a user-entered date authorizes a historical write. Reader events have no such marker.
        api.sessions.createAttempt(book, startedOn(event, journal), day, "completed")
        val waiting = rows.mark(event, "await")
        val result = api.confirmedAttempts(book).match(day, claimed) ?: return false
        rows.mark(waiting, result.toString(), clean = true)
        claimed.add(result)
        return true
    }

    private suspend fun recordStatus(event: JournalReadingEvent, status: BookOrbitReadStatus?, stale: Boolean) {
        // Progress starts the book. Never override an unread, held or wanted status with a synthetic start.
        if (event.eventType == STARTED && !stale && !status.hasStarted()) return
        if (event.eventType == STARTED && status.hasStarted()) {
            rows.queue?.session?.let { wanted?.observe(it, item, status) }
        }
        rows.mark(event, "status", clean = true)
    }
}
