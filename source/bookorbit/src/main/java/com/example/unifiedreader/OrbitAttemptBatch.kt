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
        val receipt = rows.reconcileCompletion(api, book, event, startedOn(event, journal), claimed) ?: return false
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
        recordStatus(event, day, status, newer || past)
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
            newer && !past -> {
                rows.mark(event, "superseded", clean = true)
                true
            }
            else -> createFinish(event, day, status, past)
        }
    }

    private suspend fun createFinish(
        event: JournalReadingEvent, day: LocalDate, status: BookOrbitReadStatus?, past: Boolean,
    ): Boolean {
        val later = listOfNotNull(status?.startedAt, status?.finishedAt).any { it > day }
        val start = startedOn(event, journal)
        if (past || later || status?.status == BookOrbitStatus.READ.value) {
            api.sessions.createAttempt(book, start, day, "completed")
        } else {
            api.reading.updateStatus(book, BookOrbitStatus.READ, start, day)
        }
        val waiting = rows.mark(event, "await")
        val result = api.confirmedAttempts(book).match(day, claimed) ?: return false
        rows.mark(waiting, result.toString(), clean = true)
        claimed.add(result)
        return true
    }

    private suspend fun recordStatus(
        event: JournalReadingEvent, day: LocalDate, status: BookOrbitReadStatus?, stale: Boolean,
    ) {
        if (event.eventType == STARTED && status?.status == BookOrbitStatus.WANT_TO_READ.value) {
            if (stale) return
            val receipt = api.reading.updateStatus(book, BookOrbitStatus.READING, startedAt = day)
            val confirmed = receipt?.takeIf { it.status != null } ?: api.catalog.getBook(book).readStatus
            if (!confirmed.hasStarted()) return
            rows.queue?.session?.let { wanted?.observe(it, item, confirmed) }
        } else if (event.eventType == STARTED && !stale && status.needsStart(day)) {
            api.reading.updateStatus(book, BookOrbitStatus.READING, startedAt = day)
        }
        rows.mark(event, "status", clean = true)
    }

    private fun BookOrbitReadStatus?.needsStart(day: LocalDate): Boolean = when (this?.status) {
        BookOrbitStatus.REREADING.value, BookOrbitStatus.READ.value -> false
        BookOrbitStatus.READING.value -> startedAt != day
        else -> true
    }
}
