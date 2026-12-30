package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import com.example.unifiedreader.journal.JournalReadingEventType.STARTED
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import javax.inject.Inject

internal fun Long.localDay(zone: ZoneId = ZoneId.systemDefault()): LocalDate =
    Instant.ofEpochMilli(this).atZone(zone).toLocalDate()

internal val BookOrbitReadingAttempt.completed get() = outcome == "completed" && endedOn != null

internal fun BookOrbitReadStatus?.newerThan(time: Long) =
    (this?.updatedAt.toServerEpochMillisOrNull() ?: Long.MIN_VALUE) > time

class BookOrbitAttempts @Inject constructor(
    private val rows: BookOrbitJournalStore,
    private val reader: ReaderSessionStore,
    private val wanted: BookOrbitWantToRead? = null,
) {
    // Open the new attempt before posting the position or sitting that belongs to it.
    internal suspend fun startAgain(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal): OrbitJournal {
        val start = journal.events.filter { it.eventType == STARTED }.maxByOrNull { it.occurredAtEpochMillis }
        if (start?.syncState != SyncState.DIRTY || !start.isRestart(journal.events)) return journal
        return if (openReread(api, item, journal, start)) {
            val opened = rows.mark(start, "reread", clean = true)
            journal.copy(events = journal.events.map { if (it == start) opened else it })
        } else journal
    }

    private suspend fun openReread(
        api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal, start: JournalReadingEvent,
    ): Boolean {
        val latest = journal.events.maxBy { it.occurredAtEpochMillis }
        val status = rows.forReading(item.bookId, api.catalog.getBook(item.bookId).readStatus)
        if (status.newerThan(start.occurredAtEpochMillis) || status?.status == BookOrbitStatus.REREADING.value) return false
        val attempts = api.confirmedAttempts(item.bookId)
        return if (canRestart(latest, journal, attempts)) {
            api.sessions.startReread(item.bookId)
            confirmReread(api, item, status)
        } else false
    }

    private fun canRestart(latest: JournalReadingEvent, journal: OrbitJournal, attempts: List<BookOrbitReadingAttempt>): Boolean {
        val known = journal.events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
        val finished = latest.eventType == FINISHED && attempts.match(latest.occurredAtEpochMillis.localDay(), known) != null
        return !finished && attempts.none { it.endedOn == null && it.outcome == null }
    }

    private suspend fun confirmReread(api: BookOrbitApi, item: ReadableItem, status: BookOrbitReadStatus?): Boolean {
        if (status?.status == BookOrbitStatus.WANT_TO_READ.value) {
            val confirmed = api.catalog.getBook(item.bookId).readStatus
            if (!confirmed.hasStarted()) return false
            rows.queue?.session?.let { wanted?.observe(it, item, confirmed) }
        }
        return true
    }

    private fun JournalReadingEvent.isRestart(events: List<JournalReadingEvent>) =
        events.any { it.eventType == FINISHED && it.occurredAtEpochMillis < occurredAtEpochMillis }

    internal suspend fun push(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal) {
        val events = journal.events.sortedBy { it.occurredAtEpochMillis }
        val pending = events.filter { it.syncState == SyncState.DIRTY }.map { event ->
            rows.recoverFinish(item, event, reader)
        }
        if (pending.isEmpty()) return
        val batch = OrbitAttemptBatch(rows, wanted, api, item, journal, events)
        // Reserve the one completion attributable to the position PUT before matching earlier reads.
        val automatic = pending.filter { it.eventType == FINISHED && it.hasProgressReceipt() }
        for (auto in automatic) {
            if (!batch.reserve(auto)) return
        }
        for (event in pending) {
            if (event !in automatic && !batch.send(event)) break
        }
    }
}

internal fun BookOrbitReadStatus?.hasStarted() = when (this?.status) {
    BookOrbitStatus.READING.value, BookOrbitStatus.REREADING.value, BookOrbitStatus.READ.value -> true
    else -> false
}

internal fun startedOn(event: JournalReadingEvent, journal: OrbitJournal): LocalDate {
    val end = event.occurredAtEpochMillis
    val previous = journal.events.filter { it.eventType == FINISHED && it.occurredAtEpochMillis < end }
        .maxOfOrNull { it.occurredAtEpochMillis } ?: Long.MIN_VALUE
    val first = journal.events.filter { it.eventType == STARTED }.map { it.occurredAtEpochMillis } +
        journal.sessions.map { it.startedAtEpochMillis }
    return (first.filter { it > previous && it <= end }.minOrNull() ?: end).localDay()
}

internal fun OrbitJournal.openedReread(status: BookOrbitReadStatus?, event: JournalReadingEvent) =
    status?.status == BookOrbitStatus.REREADING.value && events.filter {
        it.eventType == STARTED && it.occurredAtEpochMillis <= event.occurredAtEpochMillis
    }.maxByOrNull { it.occurredAtEpochMillis }?.remoteEventId == "reread"
